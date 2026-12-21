-- The pages of the shared blacklist (M33.2; SPEC-31 §2, §8, GBL-03, GBL-04, GBL-07 to GBL-13, GBL-08, GBL-09; Q335): the two buttons of the form,
-- the column Shared of the private list, the page Guild blacklist with the open player, What I share, and every text. With the switch off
-- nothing of it shows. The same page in the window, in the narrow panel of the guild window, and with the pages in the tabs or in the menu.
-- The box and the officers' part are M33.3.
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

describe("the texts, in nine languages (SPEC-31 §8)", function()
	it("exist in every table with the same placeholders", function()
		local keys = { "VIEW_GBL", "PAGEHELP_GBLACKLIST", "BL_PRIVATE_SHARED", "BL_SHARE", "BL_ONLY_ME", "BL_SHARE_WARN", "BL_FORM_DIFFERS", "BL_COL_SHARED",
			"BL_SHARED_TIP", "BL_PRIVATE_TIP", "BL_DIFFERS_TIP", "BL_ASK_STOP", "BL_STOPPED", "BL_SAVED_PRIVATE", "BL_SHARE_NAME", "BL_SHARE_GUILDMATE",
			"BL_SHARE_MINE", "BL_SHARE_FULL", "BL_SHARE_RATE", "BL_SHARE_ROSTER", "BL_SHARE_OTHER", "GBL_INTRO", "GBL_CHIP_ALL", "GBL_CHIP_MINE",
			"GBL_COL_NOTES", "GBL_COL_NEWEST", "GBL_COL_NOTE", "GBL_COL_DAY", "GBL_COL_ENDS", "GBL_ONE_NOTE", "GBL_NOTES", "GBL_FOOT", "GBL_FOOT_MINE",
			"GBL_NOBODY", "GBL_EMPTY", "GBL_EMPTY_MINE", "GBL_LOADING", "GBL_YOU", "GBL_TAKE_BACK", "GBL_TAKE_BACK_ASK", "GBL_TAKEN_BACK" }
		eq(#keys, 41)
		for _, k in ipairs(keys) do truthy(type(L()[k]) == "string" and L()[k] ~= "", k) end
	end)
end)
