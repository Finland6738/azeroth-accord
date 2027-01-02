-- The member card (M2.4; SPEC-05 §2): its content (Card.Describe), the officers' note permission, the characters of the
-- same account, and the frame beside or over the Roster table.
local function A() return AzerothAccord end
local function Card() return A().MemberCard end
local function V() return A().RosterView end

local BOB, BOBALT, ANN, LONE = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000A01", "Player-1-00000E0E"
local OUT = "Player-1-0000CC01"

local seeded, seed
local function setup()
	local a = AzerothAccord
	if seeded ~= a then seeded = a seed(a) end
	return a
end

local function mockGuild()
	Mock.club.fill.professions = true
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Ann", level = 60, class = "PRIEST", rank = 1, guid = ANN, zone = "Ironforge", note = "Raid lead", officerNote = "Trial passed",
			professions = { { id = 171, name = "Alchemy", rank = 300 } } },
		{ name = "Bob", level = 50, class = "MAGE", rank = 3, guid = BOB, online = false, lastOnline = { 0, 0, 3, 0 }, zone = "Stormwind" },
		{ name = "Bobalt", level = 30, class = "WARRIOR", rank = 4, guid = BOBALT, online = false, lastOnline = { 0, 0, 1, 0 } },   -- offline: a grouped row shows the character that is online, else the main (#881), and these tests click Bob's row
		{ name = "Lone", level = 20, class = "ROGUE", rank = 3, guid = LONE, note = "main: Ann" },
	} }
end

seed = function(a)
	local S = a.Store
	local function acct(guid, list, extra)
		local rec = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "T", chars = list, addonVersion = "0.2.0" }
		S:Records("accounts")[guid] = rec
	end
	acct(BOB, { { guid = BOB, name = "Bob", level = 50 }, { guid = BOBALT, name = "Bobalt", level = 30 },
		{ guid = OUT, name = "Elsewhere", level = 12, classID = 3 } })
	acct(BOBALT, { { guid = BOBALT, name = "Bobalt", level = 30 }, { guid = BOB, name = "Bob", level = 50 } })
	S:Records("recipes")[BOB .. ":164"] = { id = BOB .. ":164", author = BOB, rev = 1, time = GetServerTime() - 3 * 86400, char = BOB,
		skillLine = 164, name = "Blacksmithing", rank = 75, maxRank = 300 }
	a.Roster:MarkDirty(); a.Accounts:MarkDirty()
end

local function text(d, sectionId)
	for _, s in ipairs(d.sections) do
		if s.id == sectionId then
			local out = {}
			-- a character's second line (guild, main: 2026-11-27) after " | "
			for _, l in ipairs(s.lines) do out[#out + 1] = l.text .. (l.sub and (" | " .. l.sub) or "") end
			return out, s
		end
	end
end

local function desc(guid) setup() return Card().Describe(A().Roster:ByGUID(guid)) end

describe("the content", function()
	before_boot(function() mockGuild() end)

	it("has the title, the level and class, and the details of a member who is online", function()
		local d = desc(ANN)
		eq(d.title, "Ann"); eq(d.subtitle, "Level 60 Priest"); eq(d.classFile, "PRIEST")
		deepEq(text(d, "details"), { "Zone: Ironforge", "Online now", "Rank: Officer", "Note: Raid lead", "Officer note: Trial passed", "No Azeroth Accord detected." })
	end)

	it("says when an offline member was last seen, and shows the addon version", function()
		local lines = text(desc(BOB), "details")
		eq(lines[2], "Last online: 3 d ago")
		eq(lines[#lines], "Uses Azeroth Accord 0.2.0")
	end)

	it("shows the officers' note only when the game lets the player read it", function()
		Mock.guild.officerNoteVisible = false
		for _, l in ipairs(text(desc(ANN), "details")) do falsy(l:find("Officer note", 1, true)) end
		Mock.guild.officerNoteVisible = true
		local found = false
		for _, l in ipairs(text(desc(ANN), "details")) do if l:find("Officer note", 1, true) then found = true end end
		truthy(found)
		Mock.guild.officerNoteVisible = nil
		A().Compat.Guild.CanViewOfficerNote = function() return false end
		for _, l in ipairs(text(desc(ANN), "details")) do falsy(l:find("Officer note", 1, true), "also when the client hands the note over") end
	end)

	it("lists the professions with where each comes from", function()
		eq(text(desc(ANN), "professions")[1], "Alchemy 300")
		local bob = text(desc(BOB), "professions")
		eq(bob[1], "Blacksmithing 75/300")
		local _, section = text(desc(BOB), "professions")
		truthy(section.lines[1].muted)
		eq(text(desc(LONE), "professions")[1], "The game does not give this member's professions, and they do not use Azeroth Accord.")
		Mock.tradeskill.own = { { name = "Mining", skillLine = 186, rank = 200, maxRank = 300 } }
		A().Roster:MarkDirty()
		eq(text(desc("Player-1-0000A001"), "professions")[1], "Mining 200/300")
	end)

	it("a line read from the game has no source label: the line's tooltip says it (owner, 2026-11-30)", function()
		setup()
		local function lineOf(guid)
			Card():ShowGUID(guid)
			for _, it in ipairs(Card().frame.items) do
				if it:IsShown() and (it.text:GetText() or ""):find(guid == ANN and "Alchemy" or "Blacksmithing", 1, true) then return it end
			end
		end
		truthy(A().Shell:OpenView("roster"))
		local ann = lineOf(ANN)
		falsy(ann.prov:IsShown())
		deepEq(ann.tip, { "From the game, read now." })
		local bob = lineOf(BOB)
		truthy(bob.prov:IsShown(), "a shared value keeps its age")
	end)

	it("says so when the member has the addon but nothing was shared yet", function()
		setup()
		A().Store:Records("accounts")[ANN] = { id = ANN, author = ANN, rev = 1, time = GetServerTime(), token = "T", chars = { { guid = ANN } } }
		Mock.club.fill.professions = false
		A().Roster:MarkDirty()
		eq(text(desc(ANN), "professions")[1], "No profession data yet.")
	end)

	it("lists all the characters of the account, also outside the guild, main first (ACC-03)", function()
		local lines = text(desc(BOBALT), "account")
		deepEq(lines, { "Bob (50) | main", "Elsewhere (12) | not in guild" })
		eq(select(2, text(desc(BOBALT), "account")).lines[1].classFile, "MAGE", "the name in the class colour, not the class name")
		local d = desc(BOBALT)
		local _, section = text(d, "account")
		eq(section.lines[1].guid, BOB)
		truthy(section.lines[2].muted)
	end)

	it("says the guild and the last login of an alt outside the guild instead of 'not in guild' (M7.3)", function()
		setup()
		local rec = A().Store:Records("accounts")[BOB]
		local day = GetServerTime() - GetServerTime() % 86400
		rec.chars[3].guild, rec.chars[3].seen = "Les Chevaliers d'Épée", day - 3 * 86400
		A().Accounts:MarkDirty()
		local lines, section = text(desc(BOBALT), "account")
		deepEq(lines, { "Bob (50) | main", "Elsewhere (12) | Other guild: Les Chevaliers d'Épée · seen 3 d ago" })
		eq(section.lines[2].prov.set, "altGuild"); eq(section.lines[2].prov.source, "shared"); eq(section.lines[2].prov.author, BOB)
		-- its own card says it too, under the explanation of why it is not in the roster
		local d = Card().Describe(Card().EntryFor(OUT))
		deepEq(text(d, "details"), { "Not in this guild: listed by the member's other characters.",
			"Other guild: Les Chevaliers d'Épée · seen 3 d ago" })
		rec.chars[3].guild, rec.chars[3].seen = "", day
		A().Accounts:MarkDirty()
		eq(text(desc(BOBALT), "account")[2], "Elsewhere (12) | No guild · seen today")
		rec.chars[3].guild, rec.chars[3].seen = nil, nil
		A().Accounts:MarkDirty()
		eq(text(desc(BOBALT), "account")[2], "Elsewhere (12) | not in guild")
		deepEq(text(Card().Describe(Card().EntryFor(OUT)), "details"), { "Not in this guild: listed by the member's other characters." })
	end)

	it("tells the main that it is the main, and the others who the alts are", function()
		local lines = text(desc(BOB), "account")
		eq(lines[1], "This is the main character.")
		eq(lines[2], "Bobalt (30)")
	end)

	it("marks what the guild note declared", function()
		local lines = text(desc("Player-1-0000A001"), "account")
		deepEq(lines, { "No other character known." })
		local lone = text(desc(LONE), "account")
		eq(lone[1], "Ann (60) | main · declared in the note")
	end)

	it("describes a character outside the guild from what the account lists", function()
		setup()
		local e = Card().EntryFor(OUT)
		truthy(e.notInGuild)
		local d = Card().Describe(e)
		eq(d.title, "Elsewhere"); eq(d.subtitle, "Level 12 Hunter")
		eq(text(d, "details")[1], "Not in this guild: listed by the member's other characters.")
		isNil(Card().EntryFor("Player-1-00000000"))
		isNil(Card().EntryFor(nil))
	end)

	it("lets later steps add sections, ordered, and survives one that fails", function()
		setup()
		Card().AddSection("late", 20, function(e) return { id = "late", title = "Late", lines = { { text = "x" } } } end)
		Card().AddSection("early", 10, function(e) return { id = "early", title = "Early", lines = { { text = "y" } } } end)
		Card().AddSection("broken", 15, function(e) error("boom") end)
		Card().AddSection("none", 16, function(e) return nil end)
		local d = desc(ANN)
		eq(#d.sections, 14)  -- details, professions, account, contacts, likes (M4.3), social (M4.5), officer notes (M8.5), trial (M12.3), absence (M8.3), security (M21.5), warnings (M32.9, on since M32.7b) and timeline (M8.2: the player is an officer), and the two that work
		eq(d.sections[5].id, "likes"); eq(d.sections[6].id, "social"); eq(d.sections[7].id, "onotes"); eq(d.sections[8].id, "trial"); eq(d.sections[9].id, "absence")
		eq(d.sections[10].id, "security"); eq(d.sections[11].id, "warnings"); eq(d.sections[12].id, "timeline"); eq(d.sections[13].id, "early"); eq(d.sections[14].id, "late")
		isNil(Card().Describe("nope"))
	end)
end)

describe("the frame", function()
	before_boot(function() mockGuild() end)

	local function open()
		setup()
		Mock.Slash("/accord roster")
		Mock.Advance(2)
	end

	local function rowOf(name)
		for _, r in ipairs(V().frame.table.rows) do
			if r:IsShown() and r.cells[1]:GetText() == name then return r end
		end
	end

	it("in the Accord window the card opens in a detail window of its own beside it: the table keeps its width (owner, 2026-11-27)", function()
		open()
		local win = AzerothAccord.Window.frame
		win.GetRight = function() return UIParent:GetWidth() - 500 end   -- room for the whole card
		rowOf("Bob"):Click()
		win.GetRight = nil
		truthy(Card():IsShown())
		truthy(Card().detached)
		eq(V().inset, 0, "the table is not narrowed")
		eq(Card().frame:GetWidth(), Card().DETACHED_WIDTH)
		local point, relative, relPoint, x = Card().frame:GetPoint(1)
		eq(point, "TOPLEFT"); eq(relative, AzerothAccord.Window.frame); eq(relPoint, "TOPRIGHT"); eq(x, Card().GAP)
		truthy(Card().frame.close:IsShown()); falsy(Card().frame.back:IsShown())
		Card().frame.close:Click()
		falsy(Card():IsShown())
	end)

	it("without room on the right of the screen the detail window opens on the left", function()
		open()
		local win = AzerothAccord.Window.frame
		win.GetRight = function() return UIParent:GetWidth() - 20 end
		win.GetLeft = function() return 600 end   -- room on the left (with none on either side: Tests/test_window.lua)
		rowOf("Bob"):Click()
		local point, relative, relPoint = Card().frame:GetPoint(1)
		eq(point, "TOPRIGHT"); eq(relative, win); eq(relPoint, "TOPLEFT")
		win.GetRight, win.GetLeft = nil, nil
	end)

	it("is a side sheet: radius 16, a header of 72, padding 24 beside the window and 16 in the panel (ui-style §9.6)", function()
		open()
		rowOf("Bob"):Click()
		local f = Card().frame
		eq(Card().DETACHED_WIDTH, 400)
		eq(f.parts.fill._asset, "rr_fill_16")
		truthy(f.parts.shadow); falsy(f.parts.ring)
		eq((f.parts.fill:GetVertexColor()), (AzerothAccord.Theme.Color("surface-1")))
		eq(f.header, 72); eq(f.pad, 24)
		local _, _, _, x = f.sections[1]:GetPoint(1)
		eq(x, 24)
		_, _, _, x = f.badges[1]:GetPoint(1)
		eq(x, 24)
		local _, _, _, _, y = f.content:GetPoint(1)
		eq(y, -Card().top, "the sections start under the header, the badges and the buttons")
		truthy(Card().top >= 72 + Card().BADGES + Card().BUTTON)
		eq(f.close:GetWidth(), 32, "a dense icon button")
		Mock.RunScript(f.close, "OnEnter")
		deepEq(AzerothAccord.Widgets.Tooltip.Lines(), { "Close" }, "an icon alone has its name in a tooltip")
		Mock.RunScript(f.close, "OnLeave")
		eq(f.back.kind, "text")
		Card().frame.close:Click()
		Card().DETACH = false
		resize(V().frame, 900)
		rowOf("Bob"):Click()
		eq(f.pad, 16)
		_, _, _, x = f.sections[1]:GetPoint(1)
		eq(x, 16)
		Card().DETACH = true
	end)

	it("the detail window is narrower than 400 when the screen leaves less room", function()
		open()
		local win = AzerothAccord.Window.frame
		win.GetRight = function() return UIParent:GetWidth() - 8 - 330 end
		rowOf("Bob"):Click()
		eq(Card().frame:GetWidth(), 330)
		local point = Card().frame:GetPoint(1)
		eq(point, "TOPLEFT", "still on the right")
		win.GetRight = nil
	end)

	it("a click on a row opens the card beside the table and makes room for it (the guild window's panel)", function()
		Card().DETACH = false
		open()
		resize(V().frame, 900)
		falsy(Card():IsShown())
		rowOf("Bob"):Click()
		truthy(Card():IsShown())
		eq(Card().frame:GetParent(), V().frame)
		eq(Card().frame.title:GetText(), "Bob")
		eq(Card().frame.subtitle:GetText(), "Level 50 Mage")
		falsy(Card().narrow)
		eq(Card().frame:GetWidth(), Card().WIDTH)
		eq(V().inset, Card().WIDTH + 8)
		local _, _, _, x = V().frame.table:GetPoint(2)
		eq(x, -(Card().WIDTH + 8))
		truthy(Card().frame.close:IsShown()); falsy(Card().frame.back:IsShown())
		Card().DETACH = true
	end)

	-- a card with room for `height` points of sections: under its header, and 12 at the foot
	local function sections(height) resize(Card().frame, nil, height + Card().top + 12) end

	it("draws the sections and the lines, reusing the same frames for the next member", function()
		open()
		rowOf("Bob"):Click()
		local items = Card().frame.items
		local texts = {}
		for _, it in ipairs(items) do if it:IsShown() then texts[#texts + 1] = it.text:GetText() end end
		local heads = {}
		for _, sec in ipairs(Card().frame.sections) do if sec:IsShown() then heads[#heads + 1] = sec.heading:GetText() end end
		eq(heads[1], "DETAILS")
		for i, sec in ipairs(Card().description.sections) do
			local want = Card().SECTION_ICONS[sec.id] or "info"
			deepEq(Mock.Look(Card().frame.sections[i].icon).texCoord, { A().Assets.IconCoords(want) }, sec.id .. " has its picture")
		end
		eq(heads[2], "PROFESSIONS")
		eq(texts[1], "Zone: Stormwind")
		contains(table.concat(texts, "|"), "Blacksmithing 75/300")
		contains(table.concat(texts, "|"), "Elsewhere (12)")
		local subs = {}
		for _, it in ipairs(items) do if it:IsShown() and it.sub:IsShown() then subs[#subs + 1] = it.sub:GetText() end end
		contains(table.concat(subs, "|"), "not in guild", "the guild status on the smaller second line")
		local count = #items
		rowOf("Ann"):Click()
		eq(Card().frame.title:GetText(), "Ann")
		truthy(#items <= count + 4)
	end)

	it("shows the badges of the member and a count on the sections that list things", function()
		open()
		rowOf("Bob"):Click()
		local f = Card().frame
		local badges = {}
		for _, b in ipairs(f.badges) do if b:IsShown() then badges[#badges + 1] = b.label:GetText() end end
		deepEq(badges, { "MAIN", "0.2.0" })
		local counts = {}
		for _, sec in ipairs(f.sections) do if sec:IsShown() and sec.count:IsShown() then counts[sec.heading:GetText()] = sec.count.label:GetText() end end
		local d = Card().description
		eq(counts["PROFESSIONS"], tostring(d.sections[2].count))
		truthy(d.sections[2].count >= 1)
		eq(counts["CHARACTERS OF THE SAME ACCOUNT"], "2", "Bobalt and the character outside the guild")
		rowOf("Ann"):Click()
		local after = 0
		for _, b in ipairs(f.badges) do if b:IsShown() then after = after + 1 end end
		eq(after, #Card().Badges(Card().entry), "the badges of the new member only")
	end)

	it("the card scrolls with the wheel when its sections do not fit, and starts at the top for another member", function()
		open()
		resize(V().frame, 900)
		rowOf("Bob"):Click()
		local f = Card().frame
		sections(60)   -- a short card
		Card():Layout()
		truthy(Card():MaxScroll() > 0)
		truthy(f.bar:IsShown())
		local first = f.items[1]
		local _, _, _, _, y0 = first:GetPoint(1)
		Mock.RunScript(f, "OnMouseWheel", -1)
		local _, _, _, _, y1 = first:GetPoint(1)
		truthy(y1 > y0, "the lines moved up by the wheel step")
		Card():ScrollBy(100000)
		eq(Card().scroll, Card():MaxScroll())
		rowOf("Ann"):Click()
		eq(Card().scroll, 0)
	end)

	it("the card has the kit's scroll bar: dragged, paged, hidden when it fits, clear of the sections (#460)", function()
		open()
		resize(V().frame, 900)
		rowOf("Bob"):Click()
		local f = Card().frame
		sections(100000)
		Card():Layout()
		falsy(f.bar:IsShown(), "everything fits")
		Mock.SetScreen(1000, 768, 1)
		sections(100)
		Card():Layout()
		truthy(f.bar:IsShown())
		local total, limit = Card().contentHeight, Card():MaxScroll()
		local size = math.max(100 * 100 / total, 24)
		near(f.bar:GetHeight(), 100, 1e-6)
		near(f.bar.thumb:GetHeight(), size, 1e-6)
		local point, relative, _, x = f.bar:GetPoint(1)
		eq(point, "TOPRIGHT"); eq(relative, f.content)
		truthy(f.bar:GetWidth() - x <= Card().DENSE_PAD, "inside the padding at the right of the sections")
		local bar = f.bar
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -68)
		Mock.MoveCursor(106, 699)   -- on the thumb, 1 under its top
		Mock.RunScript(bar, "OnMouseDown", "LeftButton")
		eq(Card().scroll, 0, "grabbing moves nothing")
		Mock.MoveCursor(106, 0)
		eq(Card().scroll, limit, "dragged past the end")
		local _, _, _, _, y = bar.thumb:GetPoint(1)
		near(-y, 100 - size, 1)
		Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		Card():ScrollTo(0)
		Mock.MoveCursor(106, 700 - 99)   -- on the track under the thumb
		Mock.RunScript(bar, "OnMouseDown", "LeftButton")
		Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		eq(Card().scroll, math.min(100, limit), "one page")
	end)

	it("is over the table in a narrow panel, with a Back button", function()
		Card().DETACH = false
		open()
		resize(V().frame, 600)
		rowOf("Bob"):Click()
		truthy(Card().narrow)
		eq(V().inset, 0)
		truthy(Card().frame.back:IsShown()); falsy(Card().frame.close:IsShown())
		local _, relative = Card().frame:GetPoint(1)
		eq(relative, V().frame.toolbar)
		Card().frame.back:Click()
		falsy(Card():IsShown())
		Card().DETACH = true
	end)

	it("a click on another character of the account opens its card and selects it", function()
		open()
		resize(V().frame, 900)
		V().frame.toolbar.grouped:Click()   -- the flat list, where the alt has its own row
		rowOf("Bobalt"):Click()
		local target
		for _, it in ipairs(Card().frame.items) do if it:IsShown() and it.guid == BOB then target = it end end
		notNil(target)
		target:Click()
		eq(Card().frame.title:GetText(), "Bob")
		eq(V().selected, BOB)
		-- a character outside the guild opens too
		for _, it in ipairs(Card().frame.items) do if it:IsShown() and it.guid == OUT then target = it end end
		target:Click()
		eq(Card().frame.title:GetText(), "Elsewhere")
		eq(Card().entry.notInGuild, true)
	end)

	it("the close button closes the card, clears the selection and gives the room back", function()
		open()
		resize(V().frame, 900)
		rowOf("Bob"):Click()
		Card().frame.close:Click()
		falsy(Card():IsShown())
		isNil(V().selected)
		eq(V().inset, 0)
		for _, r in ipairs(V().frame.table.rows) do falsy(r.selection:IsShown() and r.data.entry.guid == BOB) end
	end)

	it("follows the data while open and closes when the member leaves the roster", function()
		open()
		resize(V().frame, 900)
		rowOf("Ann"):Click()
		Mock.guild.members[1].note = "Changed note"
		A().Roster:MarkDirty()
		A().Bus:Emit("ROSTER_UPDATED", 4)
		local seen = false
		for _, it in ipairs(Card().frame.items) do if it:IsShown() and it.text:GetText() == "Note: Changed note" then seen = true end end
		truthy(seen)
		table.remove(Mock.guild.members, 1)
		A().Roster:MarkDirty()
		A().Bus:Emit("ROSTER_UPDATED", 3)
		falsy(Card():IsShown())
	end)

	it("closes when the character changes guild, and never raises an error", function()
		open()
		rowOf("Bob"):Click()
		A().Bus:Emit("GUILD_CHANGED", nil, "TestRealm/Accord")
		falsy(Card():IsShown())
		eq(#Mock.errors, 0)
	end)
end)

describe("the buttons of the card (usability pass, 2026-11-30)", function()
	before_boot(function() mockGuild() end)

	local function open(name)
		setup()
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		for _, r in ipairs(V().frame.table.rows) do
			if r:IsShown() and r.cells[1]:GetText() == name then r:Click() return Card().frame end
		end
	end
	local function ids(d) local out = {} for _, a in ipairs(d.actions) do out[#out + 1] = a.id end return out end

	it("offers Whisper and Invite for another member of the guild first, with their icons", function()
		local d = desc(ANN)
		eq(ids(d)[1], "whisper"); eq(ids(d)[2], "invite")
		eq(d.actions[1].label, "Whisper"); eq(d.actions[1].icon, "chat")
		eq(d.actions[2].label, "Invite"); eq(d.actions[2].icon, "person_check")
		isNil(d.actions[2].tip, "online")
		contains(desc(BOB).actions[2].tip, "Bob", "offline: the button says so")
		for _, id in ipairs(ids(Card().Describe(Card().EntryFor(OUT)))) do truthy(id ~= "whisper" and id ~= "invite") end
	end)

	it("a click whispers or invites the member, and says in chat why it cannot", function()
		local f = open("Ann")
		local opened = {}
		local real = A().Compat.Chat.OpenWhisper
		A().Compat.Chat.OpenWhisper = function(name, text) opened[#opened + 1] = name .. "|" .. text return true end
		local sent = #Mock.chat.sent
		f.actions.whisper:Click()
		A().Compat.Chat.OpenWhisper = real
		eq(#opened, 1); contains(opened[1], "Ann"); eq(#Mock.chat.sent, sent, "the player writes and sends it")
		f.actions.invite:Click()
		deepEq(Mock.group.invites, { "Ann" })
		f = open("Bob")
		f.actions.invite:Click()
		eq(#Mock.group.invites, 1, "an offline member is not invited")
		contains(table.concat(Mock.PlainOutput(), " | "), "Bob is not online.")
	end)

	it("a line that can be clicked is at least 32 points high, with an icon before it", function()
		local f = open("Bobalt") or open("Bob")
		Card():ShowGUID(BOB)
		local line
		for _, it in ipairs(f.items) do if it:IsShown() and it.guid == BOBALT then line = it end end
		notNil(line)
		truthy(line:GetHeight() >= Card().BUTTON)
		truthy(line.icon:IsShown())
		for _, it in ipairs(f.items) do
			if it:IsShown() and not (it.guid or it.onClick) then falsy(it.icon:IsShown()) end
		end
	end)
end)

describe("choosing the main of your own account", function()
	before_boot(function() mockGuild() end)

	it("offers 'Make this my main' on your own characters that are not the main, and shares the choice", function()
		local a = setup()
		a.Accounts:RegisterSelf()
		a.Accounts:Register{ guid = "Player-1-0000A002", name = "Myalt", classID = 5, level = 70 }
		a.Accounts:Publish()
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		resize(V().frame, 900)
		eq(a.Accounts:Main(), "Player-1-0000A002", "the highest level")
		Card():ShowGUID("Player-1-0000A001")
		local button
		for _, b in ipairs(Card().frame.buttons) do if b:IsShown() and b:GetLabel() == "Make this my main" then button = b end end
		notNil(button)
		falsy(Card().frame.actions.whisper and Card().frame.actions.whisper:IsShown(), "no whisper to your own character")
		button:Click()
		eq(a.Accounts:Main(), "Player-1-0000A001")
		eq(a.Store:Get("accounts", "Player-1-0000A001").main, "Player-1-0000A001")
		for _, b in ipairs(Card().frame.buttons) do falsy(b:IsShown() and b:GetLabel() == "Make this my main", "gone once it is the main") end
	end)

	it("is not offered on other players' characters", function()
		local a = setup()
		a.Accounts:RegisterSelf()
		for _, s in ipairs(desc(BOB).sections) do
			for _, l in ipairs(s.lines) do falsy(l.text == "Make this my main") end
		end
	end)
end)

describe("Request craft under a profession (#479)", function()
	before_boot(function() mockGuild() end)

	local POTION = 2330

	local function ask()
		for _, b in ipairs(Card().frame.buttons) do
			if b:IsShown() and b:GetLabel() == "Request craft" then return b end
		end
	end

	local function open(guid)
		truthy(A().Shell:OpenView("roster"))
		Mock.Advance(2)
		Card():ShowGUID(guid)
	end

	it("opens the New order window with the member chosen; the recipe is picked there", function()
		local a = setup()
		Mock.spells.known[POTION] = { name = "Minor Healing Potion", icon = 1 }
		a.Store:Records("recipes")[ANN .. ":171"] = { id = ANN .. ":171", author = ANN, rev = 1, time = GetServerTime(),
			char = ANN, skillLine = 171, name = "Alchemy", rank = 300, maxRank = 300, ids = a.Recipes.Encode({ POTION }), n = 1 }
		open(ANN)
		notNil(ask())
		ask():Click()
		local d = a.OrdersView.dialog
		truthy(d:IsShown()); truthy(d.pick:IsShown()); falsy(d.recipe:IsShown())
		eq(d.crafter:Selected(), ANN)
		local ok, why = a.OrdersView:Place()
		eq(ok, false); eq(why, "recipe"); eq(said(d.status), "Choose a recipe first.")
		d.pick:Select(POTION)
		eq(d.recipeId, POTION); eq(d.crafter:Selected(), ANN)
		local rec = a.OrdersView:Place()
		truthy(rec); eq(rec.crafter, ANN); eq(rec.recipe, POTION)
	end)

	it("says so when no recipe of that profession is known yet", function()
		local a = setup()
		open(BOB)
		a.Store:Records("recipes")[BOB .. ":164"].ids = nil
		Mock.ClearOutput()
		ask():Click()
		contains(table.concat(Mock.PlainOutput(), " "), "No recipe of Bob for this profession is known yet.")
		falsy(a.OrdersView.dialog and a.OrdersView.dialog:IsShown())
	end)

	it("is not offered on your own characters, nor under a profession that makes nothing", function()
		local a = setup()
		falsy(a.OrdersView:CanAsk("Player-1-0000A001", 171))
		falsy(a.OrdersView:CanAsk(ANN, 182), "Herbalism")
		truthy(a.OrdersView:CanAsk(ANN, 171))
	end)
end)
