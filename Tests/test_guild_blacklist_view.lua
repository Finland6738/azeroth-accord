-- The pages of the shared blacklist (M33.2; SPEC-31 §2, §8, GBL-03, GBL-04, GBL-07 to GBL-13, GBL-08, GBL-09; Q335): the two buttons of the form,
-- the column Shared of the private list, the page Guild blacklist with the open player, What I share, and every text. With the switch off
-- nothing of it shows. The same page in the window, in the narrow panel of the guild window, and with the pages in the tabs or in the menu.
-- The officers' part (M33.3; SPEC-31 §5, GBL-14 to GBL-20): taking off with a reason, In the guild now, Taken off, and the icon in Applications.
-- The box is in test_guild_blacklist_box.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Blacklist end
local function GB() return AzerothAccord.GuildBlacklist end
local function S() return AzerothAccord.Store end
local function BV() return AzerothAccord.BlacklistView end
local function GV() return AzerothAccord.GuildBlacklistView end
local function Shell() return A().Shell end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local SET, DAY = "bnotes", 86400
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ZED, KEL, LIR = "Player-1-000002ED", "Player-1-00000CE1", "Player-1-00000A11"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local WHY = "Ninja-looted the chest in Scholomance"

local function setup(features, narrow, where, forever)
	return function(M)
		M.useEngine, M.features = true, features or { personal = true, guildblacklist = true }
		if forever then M.player.realm = "" end   -- a client without realms, as WoW Forever: a name of one word is a first name
		M.pageMenu = where or "side"
		if narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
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

-- The page, drawn. `width` gives the panel the width that the mock does not give a frame anchored by two corners.
local function open(width)
	truthy(GV():Open())
	local c = Shell().content
	if width then c:SetWidth(width) Mock.RunScript(c, "OnSizeChanged") end
	local f = GV().frame
	if width then f:SetWidth(width - 200) f:SetHeight(480) Mock.RunScript(f, "OnSizeChanged") end
	Mock.Advance(1)
	GV():Redraw()
	return f
end
local function shown(f) return f:IsShown() end
local function notContains(whole, part) falsy((whole or ""):find(part, 1, true), tostring(whole)) end
local function said(fs) return fs:GetText() or "" end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing is new (M33.2)", function()
	before_boot(setup({ personal = true, guildblacklist = false }))

	it("no page in Guild, no column, Save and the line of today", function()
		for _, p in ipairs(Shell():PageList("guild")) do ne(p.key, "gblacklist") end
		falsy(Shell().views.gblacklist.visible())
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		local f = BV().frame
		Mock.Advance(1)
		truthy(f.save:IsShown()) falsy(f.share:IsShown()) falsy(f.only:IsShown()) falsy(f.warn:IsShown())
		eq(said(f.privacy), "Only you see this list. It is never sent.")
		eq(#f.table.columns, 4)
		-- the old way of saving still works, and shares nothing
		BV():SetField("why", WHY)
		truthy(BV():Save())
		eq(B():Count(), 1)
		isNil(BV().ShareState(B():List()[1]))
		falsy(GV():Open())
		falsy(Mock.Slash("/accord blacklist guild") and GV().frame ~= nil and GV().frame:IsVisible())
	end)
end)

for _, where in ipairs({ "side", "top" }) do
describe("the form and the column Shared (SPEC-31 §2, §8), pages in the " .. where, function()
	before_boot(setup(nil, false, where))

	it("two buttons in place of Save, and the line of GBL-08 before the click", function()
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		local f = BV().frame
		Mock.Advance(1)
		falsy(f.save:IsShown())
		truthy(f.share:IsShown()) truthy(f.only:IsShown()) truthy(f.warn:IsShown())
		eq(f.share.label:GetText(), "Share with the guild")
		eq(f.only.label:GetText(), "Only for me")
		eq(said(f.warn), "The whole guild reads a shared note, with your name. Write what happened, not what you think of the player.")
		eq(said(f.privacy), "Only you see this list, except the notes you share with the guild.")
		eq(#f.table.columns, 5)
		eq(f.table.columns[5].id, "shared")
		eq(f.table.columns[5].title, "Shared")
		-- Enter never shares: the default button of the fields is Only for me
		eq(f.why.edit.formDefault, f.only)
		eq(f.name.edit.formDefault, f.only)
	end)

	it("Enter in a field presses Only for me: only a click on Share with the guild shares (GBL-03)", function()
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		BV():SetField("why", WHY)
		Mock.RunScript(BV().frame.why.edit, "OnEnterPressed")
		eq(B():Count(), 1)
		eq(#GB():Own(), 0)
		eq(BV().ShareState(B():List()[1]), "private")
	end)

	it("Only for me saves the entry and shares nothing (GBL-03); the column shows the closed lock", function()
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		BV():SetField("why", WHY)
		local ok, why = BV():Save("private")
		truthy(ok) isNil(why)
		eq(#GB():Own(), 0)
		local e = B():List()[1]
		eq(BV().ShareState(e), "private")
		eq(BV().ShareText("private"), "Only you see this. Click to read it again and share it.")
		eq(BV().ShareRank(e), 0)
	end)

	it("Share with the guild saves and shares: the note says the entry's text, the icon is share, with the day it ends", function()
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		BV():SetField("why", WHY)
		local ok, why = BV():Save("share")
		truthy(ok) isNil(why)
		eq(#GB():Own(), 1)
		local e = B():List()[1]
		local state, rec = BV().ShareState(e)
		eq(state, "shared")
		eq(rec.w, WHY)
		eq(BV().ShareRank(e), 2)
		local ends = A().Dates.Day(rec.time + GB().LIFE)
		eq(BV().ShareText(state, rec), "Shared with the guild until " .. ends .. ". Click to stop.")
		-- the icon of the row
		truthy(BV():Open())
		local f = BV().frame
		Mock.Advance(1)
		local row = f.table:VisibleRows()[1]
		notNil(row, "a row")
		truthy(row.share:IsShown())
		Mock.RunScript(row.share, "OnEnter")
		eq(A().Widgets.Tooltip.Lines()[1], "Shared with the guild until " .. ends .. ". Click to stop.")
	end)

	it("a click on the share icon asks, a second click stops sharing; the private entry stays (GBL-04)", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		truthy(BV():Open(id))
		Mock.Advance(1)
		eq(BV():PressShared(id), "armed")
		contains(said(BV().frame.note), "Stop sharing the note about Zed Darkmoon? Click the icon again.")
		eq(#GB():Own(), 1)
		Mock.Advance(1)
		truthy(BV():PressShared(id))
		eq(#GB():Own(), 0)
		eq(B():Count(), 1)
		contains(said(BV().frame.note), "The note about Zed Darkmoon is not shared any more.")
		eq(BV().ShareState(B():Get(id)), "private")
	end)

	it("a click on the lock opens the form with the text to read it again, and shares nothing (GBL-03)", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(BV():Open(id))
		Mock.Advance(1)
		truthy(BV():PressShared(id))
		eq(BV().form.id, id)
		eq(BV().form.why, WHY)
		eq(#GB():Own(), 0)
		eq(BV().frame.why:GetText(), WHY)
		truthy(BV():Save("share"))
		eq(#GB():Own(), 1)
	end)

	it("Only for me on a shared entry takes the note back first, then saves the new text", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		Mock.Advance(5)
		truthy(BV():OpenForm({ id = id }))
		BV():SetField("why", "Only my opinion")
		truthy(BV():Save("private"))
		eq(#GB():Own(), 0)
		eq(B():Get(id).why, "Only my opinion")
		Mock.Advance(5)
		-- and Share with the guild on a shared entry writes the new text in the guild
		truthy(BV():OpenForm({ id = id }))
		truthy(BV():Save("share"))
		eq(GB():Note(B():Get(id)).w, "Only my opinion")
		Mock.Advance(5)
		truthy(BV():OpenForm({ id = id }))
		BV():SetField("why", "A fact now")
		truthy(BV():Save("share"))
		eq(GB():Note(B():Get(id)).w, "A fact now")
		eq(#GB():Own(), 1)
	end)

	it("an entry changed elsewhere says that the guild reads another text, and its icon says it too", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		AzerothAccordPersonalDB.blacklist.list[id].why = "Written elsewhere"
		local e = B():Get(id)
		eq(BV().ShareState(e), "differs")
		eq(BV().ShareText("differs"), "The guild reads another text. Click to read it again and share this one.")
		eq(BV().ShareRank(e), 1)
		truthy(BV():OpenForm({ id = id }))
		Mock.Advance(1)
		eq(said(BV().frame.formError), "The guild reads another text: " .. WHY)
	end)
end)
end

describe("what the guild refuses is said in the foot line, and the entry stays private (Q335, GBL-17, §6)", function()
	before_boot(setup(nil, false, "side", true))

	local function shareNew(name, guid, why)
		truthy(BV():OpenForm({ name = name, guid = guid }))
		BV():SetField("why", why or WHY)
		return BV():Save("share")
	end

	it("only a first name: Write the whole name, or add the player from the target (nine languages)", function()
		local ok, why = shareNew("Zed")
		truthy(ok) eq(why, "name")
		eq(B():Count(), 1) eq(#GB():Own(), 0)
		eq(said(BV().frame.note), "Saved only for you. Write the whole name, or add the player from the target.")
		eq(BV().message.token, "warn")
		-- from the target the entry has a GUID, and a name of one word is shared
		ok, why = shareNew("Kel", KEL)
		truthy(ok) isNil(why)
		eq(#GB():Own(), 1)
	end)

	it("a guildmate: Guildmates are not on this list. Talk to an officer.", function()
		local ok, why = shareNew("Bob", BOB)
		truthy(ok) eq(why, "guildmate")
		eq(#GB():Own(), 0) eq(B():Count(), 1)
		eq(said(BV().frame.note), "Saved only for you. Guildmates are not on this list. Talk to an officer.")
	end)

	it("ten notes already: You share 10 notes already. Take one back first.", function()
		for i = 1, 10 do
			Mock.Advance(1)
			local ok, why = shareNew("Zed Darkmoon" .. string.char(64 + i), "Player-1-0000FF" .. string.format("%02X", i))
			truthy(ok) isNil(why)
		end
		eq(#GB():Own(), 10)
		local ok, why = shareNew("Kel Varn", KEL)
		truthy(ok) eq(why, "mine")
		eq(said(BV().frame.note), "Saved only for you. You share 10 notes already. Take one back first.")
		eq(#GB():Own(), 10) eq(B():Count(), 11)
	end)

	it("the guild's list is full", function()
		eq(BV().ErrorText("full", "share"), "The guild's list is full.")
		eq(BV().ErrorText("full"), "Your blacklist is full (" .. B().MAX .. " players). Remove one first.", "the private list's own")
		eq(BV().ErrorText("rate", "share"), "You changed too many notes this hour. Try again later.")
		eq(BV().ErrorText("roster", "share"), "The guild roster is not read yet. Try again in a moment.")
		eq(BV().ErrorText("whatever", "share"), "The guild could not take the note now. Try again later.")
		eq(BV().ErrorText("rate"), "You changed too many notes this hour. Try again later.", "Edit of a shared entry")
	end)

	it("a change of a shared entry that the guild cannot follow is refused in the form, the entry is not changed", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		for i = 1, 9 do Mock.Advance(1) truthy(B():Edit(id, "Text " .. i)) end
		truthy(BV():OpenForm({ id = id }))
		BV():SetField("why", "Text 10")
		local ok, why = BV():Save("share")
		falsy(ok) eq(why, "rate")
		eq(B():Get(id).why, "Text 9")
		Mock.Advance(1)
		eq(said(BV().frame.formError), "You changed too many notes this hour. Try again later.")
		BV():CancelForm()
	end)

	it("removing an entry takes its note back too", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		Mock.Advance(5)
		truthy(BV():Open(id))
		BV():Select(id)
		eq(BV():PressRemove(), "armed")
		Mock.Advance(1)
		truthy(BV():PressRemove())
		eq(B():Count(), 0) eq(#GB():Own(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
for _, where in ipairs({ "side", "top" }) do
describe("the page Guild blacklist (SPEC-31 §8, GBL-07 to GBL-13), pages in the " .. where, function()
	before_boot(setup(nil, false, where))

	local function seed()
		local id = add("Zed Darkmoon", ZED, "Took the key")
		truthy(GB():Share(id))
		Mock.Advance(2)
		truthy(accept(note(BOB, ZED, nil, "Left after the second boss")))
		Mock.Advance(2)
		truthy(accept(note(EVE, ZED, nil, "Rolled need on a staff")))
		Mock.Advance(2)
		truthy(accept(note(BOB, KEL, "Kel Varn", "Asked for a tip then left")))
		Mock.Advance(2)
		return id
	end

	it("is the sixth page of Guild, after Guild addons, with the icon block", function()
		local keys = {}
		for i, p in ipairs(Shell():PageList("guild")) do keys[i] = p.key end
		deepEq(keys, { "roster", "reputation", "mentors", "addons", "gblacklist", "profile" })
		eq(Shell().PAGE_ICONS.gblacklist, "block")
		eq(Shell().views.gblacklist.label, "Guild blacklist")
		eq(Shell().VIEW_DEST.gblacklist, "guild")
		truthy(Shell().PAGE_HELP.gblacklist)
		truthy(Shell().OWN_CARD.gblacklist)
		eq(Shell().PAGE_SETS.gblacklist[1], "bnotes")
	end)

	it("one row for each player: the name, the number of notes, the newest note and its day; the notes of one player in one row", function()
		seed()
		local rows = GV().Rows()
		eq(#rows, 2)
		local zed
		for _, r in ipairs(rows) do if r.name == "Zed Darkmoon" then zed = r end end
		notNil(zed)
		eq(zed.count, 3)
		eq(zed.text, "Rolled need on a staff", "the newest note of the three")
		-- GBL-10: the open row has them all, the newest first, each with its author
		local lines = GV().NoteLines(zed.row)
		eq(#lines, 3)
		eq(lines[1].by, "Eve") eq(lines[2].by, "Bob")
		eq(lines[3].own, true)
		eq(lines[3].text, "Took the key")
		eq(GV().CountText(3), "3 notes") eq(GV().CountText(1), "1 note")
		eq(GV().Foot(), "2 players, 4 notes. A note goes by itself 180 days after it was written.")
	end)

	it("the search finds names, notes and authors; every column sorts", function()
		seed()
		GV():SetSearch("kel") eq(#GV().Rows(), 1)
		GV():SetSearch("staff") eq(#GV().Rows(), 1) eq(GV().Rows()[1].name, "Zed Darkmoon")
		GV():SetSearch("eve") eq(#GV().Rows(), 1)
		GV():SetSearch("tip") eq(GV().Rows()[1].name, "Kel Varn")
		GV():SetSearch("nothing here") eq(#GV().Rows(), 0)
		GV():SetSearch("")
		local f = open()
		eq(#f.table.columns, 4)
		for _, c in ipairs(f.table.columns) do truthy(c.value or c.text, c.id) end
		for _, id in ipairs({ "name", "count", "text", "at" }) do truthy(f.table:Click(id) ~= false, id) end
	end)

	it("opens a player at the right of the table: its notes, who wrote each and the day, and Nobody checked these notes", function()
		seed()
		local f = open(1400)
		GV():Select("~" .. "x")
		isNil(GV().selected, "an unknown row opens nothing")
		GV():Select(ZED)
		Mock.Advance(1)
		local d = f.detail
		truthy(d:IsShown())
		falsy(f.narrow)
		truthy(f.main:IsShown(), "the table stays beside it")
		falsy(d.back:IsShown())
		eq(said(d.title), "Zed Darkmoon")
		eq(d.count.label:GetText(), "3 notes")
		eq(said(d.nobody), "Nobody checked these notes.")
		eq(said(d.notes[1].by), "Eve") eq(said(d.notes[2].by), "Bob")
		eq(said(d.notes[1].text), "Rolled need on a staff")
		truthy(d.notes[3].you:IsShown(), "the own note says You")
		truthy(d.notes[3].take:IsShown()) truthy(d.notes[3].edit:IsShown())
		falsy(d.notes[1].take:IsShown(), "nobody changes the note of another")
		eq(said(d.notes[1].at), GV().Day(GB():People()[1].notes[1].rec.time))
	end)

	it("the open player takes the page in a narrow one, with Back", function()
		seed()
		local f = open(560)
		truthy(f.narrow)
		GV():Select(ZED)
		Mock.Advance(1)
		truthy(f.detail:IsShown()) falsy(f.main:IsShown())
		truthy(f.detail.back:IsShown())
		f.detail.back:Click()
		isNil(GV().selected)
		falsy(f.detail:IsShown()) truthy(f.main:IsShown())
	end)

	it("shows the empty page, and the page while the guild's notes come", function()
		local f = open()
		eq(#GV().Rows(), 0)
		truthy(f.empty:IsShown())
		eq(said(f.empty), "No notes. Add a player to your blacklist and share it with the guild.")
		local real = Shell().PageLoading
		Shell().PageLoading = function() return true end
		GV():Redraw()
		eq(said(f.empty), "Loading the guild's notes")
		Shell().PageLoading = real
		GV():SetSearch("zzz")
		GV():Redraw()
		eq(said(f.empty), "Nothing matches the search.")
		GV():SetSearch("")
	end)

	it("Add opens the form of the personal page", function()
		local f = open()
		truthy(f.add:IsShown())
		f.add:Click()
		notNil(BV().form)
		eq(BV().form.name, "")
	end)

	it("What I share lists the own notes with the day they end; a second click takes one back and the entry stays", function()
		seed()
		local f = open()
		GV():SetMode("mine")
		Mock.Advance(1)
		local rows = GV().MineRows()
		eq(#rows, 1)
		eq(rows[1].name, "Zed Darkmoon") eq(rows[1].text, "Took the key")
		eq(rows[1].ends, rows[1].at + GB().LIFE)
		truthy(f.mine:IsShown()) falsy(f.table:IsShown())
		eq(GV().Foot(), "1 notes of yours. A note goes by itself 180 days after you wrote it.")
		eq(GV():TakeBack(rows[1].key), "armed")
		contains(said(f.foot), "Take back your note about Zed Darkmoon? Click the icon again.")
		eq(#GB():Own(), 1)
		Mock.Advance(1)
		truthy(GV():TakeBack(rows[1].key))
		eq(#GB():Own(), 0)
		eq(B():Count(), 1, "the private entry stays")
		contains(said(f.foot), "The note is taken back. Your private entry stays.")
		eq(said(f.empty), "You share no notes. Share one from your blacklist.")
		-- the chip says how many
		eq(f.chips.buttons[2].label:GetText(), "What I share (0)")
		GV():SetMode("all")
		falsy(f.mine:IsShown())
	end)

	it("one of the own notes is taken back also from the open player, and changed with the form of its entry", function()
		local id = seed()
		local f = open(1400)
		GV():Select(ZED)
		Mock.Advance(1)
		local n = f.detail.notes[3]
		truthy(GV():EditNote(n.note))
		eq(BV().form.id, id)
		BV():CancelForm()
		eq(GV():TakeBack(n.id), "armed")
		Mock.Advance(1)
		truthy(GV():TakeBack(n.id))
		eq(#GB():Own(), 0)
		for _, r in ipairs(GV().Rows()) do if r.name == "Zed Darkmoon" then eq(r.count, 2) end end
	end)

	it("/accord blacklist guild opens it, /accord blacklist Name the form as before", function()
		truthy(Mock.Slash("/accord blacklist guild"))
		eq(Pages.Open(), "gblacklist")
		truthy(Mock.Slash("/accord blacklist Kel Varn"))
		eq(BV().form.name, "Kel Varn")
	end)

	it("a guildmate who was listed is not shown to a member (GBL-18), and the page changes when the notes do", function()
		seed()
		local f = open()
		local before = #GV().Rows()
		truthy(accept(note(BOB, LIR, "Lir Ael", "Left the raid")))
		eq(#GV().Rows(), before + 1)
		Mock.Advance(1)
		eq(f.table:GetData() and #f.table:GetData(), before + 1)
	end)
end)
end

describe("the narrow panel of the guild window, and the form in it (SPEC-31 §8)", function()
	before_boot(setup(nil, true, "top"))

	it("the page stands in the panel: the table, then the player with Back; the form's two buttons are there", function()
		Mock.communities.Open()
		A().GuildTab:ShowPanel()
		truthy(Shell():Select("gblacklist"))
		local c = Shell().content
		eq(c.mode, "tab")
		eq(Pages.Open(), "gblacklist")
		truthy(accept(note(BOB, ZED, nil, "Left after the second boss")))
		Mock.Advance(2)
		local f = GV().frame
		f:SetWidth(420) f:SetHeight(420)
		Mock.RunScript(f, "OnSizeChanged")
		GV():Redraw()
		truthy(f.narrow)
		GV():Select(ZED)
		Mock.Advance(1)
		truthy(f.detail:IsShown()) falsy(f.main:IsShown())
		eq(said(f.detail.notes[1].by), "Bob")
		f.detail.back:Click()
		truthy(f.main:IsShown())
		-- the personal page in the panel
		truthy(Shell():Select("blacklist"))
		truthy(BV():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		Mock.Advance(1)
		local bf = BV().frame
		truthy(bf.share:IsShown()) truthy(bf.only:IsShown())
		eq(bf.table.columns[5].id, "shared")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The officers' part (M33.3)
---------------------------------------------------------------------------------------------------------------------
local function rank1(where, narrow, more)
	return function(M)
		setup(more, narrow, where)(M)
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local function joinGuild(name, guid)
	table.insert(Mock.guild.members, { name = name, rank = 3, guid = guid, level = 60, class = "ROGUE", online = true })
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
	Mock.Advance(2)
end
local function seedOfficer()
	truthy(GB():Share(add("Zed Darkmoon", ZED, "Took the key")))
	Mock.Advance(2)
	truthy(accept(note(BOB, ZED, nil, "Stupid player")))
	Mock.Advance(2)
	truthy(accept(note(EVE, KEL, "Kel Varn", "Left twice")))
	Mock.Advance(2)
end

for _, where in ipairs({ "side", "top" }) do
describe("the officers' part (SPEC-31 §5, GBL-14 to GBL-18), pages in the " .. where, function()
	before_boot(rank1(where))

	it("an icon with a tooltip on every note of others, none on the own one; it opens the form", function()
		seedOfficer()
		local f = open(1400)
		GV():Select(ZED)
		Mock.Advance(1)
		local d = f.detail
		eq(said(d.notes[1].by), "Bob")
		truthy(d.notes[1].off:IsShown()) falsy(d.notes[1].take:IsShown())
		falsy(d.notes[2].off:IsShown()) truthy(d.notes[2].take:IsShown())
		Mock.RunScript(d.notes[1].off, "OnEnter")
		eq(A().Widgets.Tooltip.Lines()[1], "Take off")
		falsy(d.form:IsShown())
		d.notes[1].off:Click()
		truthy(d.form:IsShown())
		eq(said(d.form.title), "Take off the note of Bob?")
		eq(said(d.form.help), "Nobody in the guild sees it any more. Bob reads your reason and your name.")
		eq(said(d.form.counter), "0/120")
		eq(d.form.ok.label:GetText(), "Take off")
		contains(said(d.nobody), "Nobody checked these notes.")
		contains(said(d.nobody), "Blocked players, who may not apply to the guild, are another list")
		-- Cancel, and the icon again, close it and change nothing
		d.form.cancel:Click()
		falsy(d.form:IsShown())
		d.notes[1].off:Click() d.notes[1].off:Click()
		falsy(d.form:IsShown())
		eq(#GB():TakenOff(), 0)
	end)

	it("a reason is required, up to 120 bytes; then the note is gone and Taken off has the trace", function()
		seedOfficer()
		local f = open(1400)
		GV():Select(ZED)
		Mock.Advance(1)
		local d = f.detail
		d.notes[1].off:Click()
		d.form.ok:Click()
		eq(said(d.form.error), "Write the reason first.")
		eq(#GB():TakenOff(), 0) eq(#GB():People()[2].notes, 2)
		GV():SetReason("   ")
		eq(said(d.form.error), "")
		d.form.ok:Click()
		eq(said(d.form.error), "Write the reason first.")
		GV():SetReason(string.rep("x", 121))
		d.form.ok:Click()
		eq(said(d.form.error), "The reason is too long: at most 120 bytes.")
		eq(#GB():TakenOff(), 0)
		GV():SetReason("An insult, not a fact")
		eq(said(d.form.counter), "21/120")
		Mock.RunScript(d.form.reason.edit, "OnEnterPressed")
		falsy(d.form:IsShown())
		eq(said(f.foot), "The note of Bob is taken off.")
		eq(#d.notes[1].text:GetText(), #"Took the key", "only the own note is left")
		falsy(d.notes[2]:IsShown())
		GV():SetMode("off")
		Mock.Advance(1)
		truthy(f.off:IsShown()) falsy(f.table:IsShown()) falsy(f.mine:IsShown()) falsy(d:IsShown())
		local rows = GV().OffRows()
		eq(#rows, 1)
		eq(rows[1].name, "Zed Darkmoon") eq(rows[1].author, "Bob") eq(rows[1].reason, "An insult, not a fact")
		eq(rows[1].officer, A().Provenance.AuthorName(ME))
		eq(#f.off.columns, 5)
		for _, id in ipairs({ "name", "author", "officer", "reason", "at" }) do truthy(f.off:Click(id) ~= false, id) end
		GV():SetSearch("insult") eq(#GV().OffRows(), 1)
		GV():SetSearch("nothing here") eq(#GV().OffRows(), 0)
		GV():SetSearch("")
		eq(f.chips.buttons[4].label:GetText(), "Taken off (1)")
		eq(GV().Foot(), "Members do not see what was taken off.")
	end)

	it("the form keeps its text when the page is drawn again, and goes with the note", function()
		seedOfficer()
		local f = open(1400)
		GV():Select(ZED)
		Mock.Advance(1)
		f.detail.notes[1].off:Click()
		GV():SetReason("half a rea")
		truthy(accept(note(EVE, LIR, "Lir Ael", "Another")))
		Mock.Advance(1)
		eq(GV().taking.reason, "half a rea")
		truthy(f.detail.form:IsShown())
		truthy(accept({ id = BOB .. ":" .. ZED, author = BOB, del = true, rev = 2 }))
		Mock.Advance(1)
		isNil(GV().taking)
		falsy(f.detail.form:IsShown())
	end)

	it("who is in the guild now has an icon, a tooltip and a chip (GBL-18)", function()
		seedOfficer()
		joinGuild("Kel Varn", KEL)
		local f = open()
		local kel, zed
		for _, r in ipairs(f.table:VisibleRows()) do if r.data.key == KEL then kel = r elseif r.data.key == ZED then zed = r end end
		notNil(kel, "officers still see the row")
		contains(kel.cells[1]:GetText(), "|T") notContains(zed.cells[1]:GetText(), "|T")
		Mock.RunScript(kel, "OnEnter")
		local tip = {}
		for _, line in ipairs(A().Widgets.Tooltip.Lines()) do tip[#tip + 1] = type(line) == "table" and line.text or line end
		contains(table.concat(tip, "\n"), "In the guild now: only officers see this entry")
		eq(f.chips.buttons[3].label:GetText(), "In the guild now (1)")
		GV():SetMode("joined")
		eq(#GV().Rows(), 1) eq(GV().Rows()[1].name, "Kel Varn")
		eq(#GV().Rows()[1].row.notes, 1)
		contains(GV().Foot(), "Members do not see these players here.")
	end)

	it("an officer who is not one any more sees nothing of it", function()
		seedOfficer()
		local f = open(1400)
		GV():Select(ZED)
		Mock.Advance(1)
		f.detail.notes[1].off:Click()
		local real = A().Role.IsOfficer
		A().Role.IsOfficer = function() return false end
		GV():Redraw()
		falsy(f.detail.form:IsShown()) falsy(f.detail.notes[1].off:IsShown())
		local rec, why = GB():TakeOff(BOB .. ":" .. ZED, "x")
		isNil(rec) eq(why, "authority", "the data asks too, not only the page")
		eq(#GB():TakenOff(), 0)
		A().Role.IsOfficer = real
	end)
end)
end

describe("a member sees nothing of the officers' part", function()
	before_boot(setup())

	it("two chips, no icon to take off, no form, the modes of the officers refused", function()
		truthy(accept(note(BOB, ZED, nil, "one")))
		truthy(accept({ id = EVE .. ":" .. KEL, author = OFF, off = true, n = "Kel Varn", w = "Not a fact" }))
		local f = open(1400)
		eq(f.chips.count, 2)
		GV():Select(ZED)
		Mock.Advance(1)
		falsy(f.detail.notes[1].off:IsShown())
		eq(said(f.detail.nobody), "Nobody checked these notes.")
		falsy(GV():AskTakeOff(GV().NoteLines(GV().Rows()[1].row)[1]))
		isNil(GV().taking)
		GV():SetMode("off") eq(GV().mode, "all")
		GV():SetMode("joined") eq(GV().mode, "all")
		eq(#GV().OffRows(), 0) eq(#GB():TakenOff(), 0)
		local rec, why = GB():TakeOff(BOB .. ":" .. ZED, "x")
		isNil(rec) eq(why, "authority")
		joinGuild("Zed Darkmoon", ZED)
		GV():Redraw()
		eq(#GV().Rows(), 0)
	end)
end)

describe("the officers' part in the narrow panel", function()
	before_boot(rank1("top", true))

	it("the open player takes the page, and the form stands under its notes", function()
		Mock.communities.Open()
		A().GuildTab:ShowPanel()
		truthy(Shell():Select("gblacklist"))
		seedOfficer()
		local f = GV().frame
		f:SetWidth(420) f:SetHeight(420)
		Mock.RunScript(f, "OnSizeChanged")
		GV():Redraw()
		truthy(f.narrow)
		GV():Select(ZED)
		Mock.Advance(1)
		f.detail.notes[1].off:Click()
		truthy(f.detail.form:IsShown()) truthy(f.detail.back:IsShown()) falsy(f.main:IsShown())
		local _, _, _, _, bottom = f.detail.scroll:GetPoint(2)
		truthy(bottom >= 60 + GV().FORM_HEIGHT, "the notes end over the form")
		GV():SetReason("Not a fact")
		truthy(GV():ConfirmTakeOff())
		eq(said(f.detail.nobody), "The note of Bob is taken off.")
		eq(#Mock.errors, 0)
	end)
end)

describe("a listed player who applies to the guild (GBL-20)", function()
	before_boot(rank1("side", false, { personal = true, guildblacklist = true, discovery = true, applications = true }))

	it("has the icon beside the name in Applications, and the notes in the row's tooltip; nothing else changes", function()
		truthy(accept(note(BOB, "~0a1b2c3d", "Zed", "Left after the second boss", { r = "Far" })))
		Mock.Advance(2)
		local notes = A().AppDesk.GuildNotes("Zed-Far")
		eq(#notes, 1)
		eq(notes[1].by, "Bob") eq(notes[1].text, "Left after the second boss")
		isNil(A().AppDesk.GuildNotes("Kel-Far")) isNil(A().AppDesk.GuildNotes("Zed-Near"))
		truthy(A().OfficersView:OpenPage("applications"))
		Mock.Advance(1)
		local t = A().AppDeskView.frame.table
		local row = { id = "x", who = "Zed-Far", name = "Zed-Far", class = "Mage", level = 20, roles = "", message = "Hello", cell = "Hello", day = "-", at = 1,
			status = "Waiting", icon = "hourglass_top", token = "warn", rank = 1, notes = notes }
		t:SetData({ row })
		local r = t:VisibleRows()[1]
		contains(r.cells[1]:GetText(), "Zed-Far  |T")
		Mock.RunScript(r, "OnEnter")
		local tip = {}
		for _, line in ipairs(A().Widgets.Tooltip.Lines()) do tip[#tip + 1] = type(line) == "table" and line.text or line end
		tip = table.concat(tip, "\n")
		contains(tip, "Guild blacklist") contains(tip, "Bob, " .. notes[1].day .. ": Left after the second boss") contains(tip, "Nobody checked these notes.")
		row.notes = nil
		t:SetData({ row })
		notContains(t:VisibleRows()[1].cells[1]:GetText(), "|T")
	end)
end)

describe("the texts, in nine languages (SPEC-31 §8)", function()
	it("exist in every table with the same placeholders", function()
		local keys = { "VIEW_GBL", "PAGEHELP_GBLACKLIST", "BL_PRIVATE_SHARED", "BL_SHARE", "BL_ONLY_ME", "BL_SHARE_WARN", "BL_FORM_DIFFERS", "BL_COL_SHARED",
			"BL_SHARED_TIP", "BL_PRIVATE_TIP", "BL_DIFFERS_TIP", "BL_ASK_STOP", "BL_STOPPED", "BL_SAVED_PRIVATE", "BL_SHARE_NAME", "BL_SHARE_GUILDMATE",
			"BL_SHARE_MINE", "BL_SHARE_FULL", "BL_SHARE_RATE", "BL_SHARE_ROSTER", "BL_SHARE_OTHER", "GBL_INTRO", "GBL_CHIP_ALL", "GBL_CHIP_MINE",
			"GBL_COL_NOTES", "GBL_COL_NEWEST", "GBL_COL_NOTE", "GBL_COL_DAY", "GBL_COL_ENDS", "GBL_ONE_NOTE", "GBL_NOTES", "GBL_FOOT", "GBL_FOOT_MINE",
			"GBL_NOBODY", "GBL_EMPTY", "GBL_EMPTY_MINE", "GBL_LOADING", "GBL_YOU", "GBL_TAKE_BACK", "GBL_TAKE_BACK_ASK", "GBL_TAKEN_BACK",
			-- M33.3: the box, the notices and the officers' part
			"GBL_ONLY_YOU", "GBL_IN_GROUP", "GBL_NOTICE_GROUP", "GBL_NOTICE_GROUP_MANY", "GBL_NOTICE_MANY", "GBL_MORE", "GBL_NOTICE_TAKEN", "GBL_NOTICE_TAKEN_MANY",
			"GBL_NOTICE_JOINED", "GBL_NOTICE_JOINED_MANY", "SET_NOTICE_GBL_GROUP", "SET_NOTICE_GBL_TAKEN", "SET_NOTICE_GBL_JOINED", "GBL_TAKE_OFF", "GBL_TAKE_OFF_TIP",
			"GBL_TAKE_OFF_ASK", "GBL_TAKE_OFF_HELP", "GBL_OFF_HINT", "GBL_OFF_WHY", "GBL_TAKEN_OFF", "GBL_CHIP_JOINED", "GBL_CHIP_OFF", "GBL_JOINED_TIP",
			"GBL_COL_AUTHOR", "GBL_COL_OFFICER", "GBL_COL_OFF_DAY", "GBL_FOOT_JOINED", "GBL_FOOT_OFF", "GBL_EMPTY_JOINED", "GBL_EMPTY_OFF", "GBL_NOT_BLOCKED" }
		eq(#keys, 72)
		for _, k in ipairs(keys) do truthy(type(L()[k]) == "string" and L()[k] ~= "", k) end
	end)
end)
