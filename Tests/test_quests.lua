-- The Quests page (M16.4; SPEC-20 §2.3, §7, §8, §10; SPEC-10 Q84, Q86): one row per quest counting the characters (two
-- characters with the same quest make one row counting 2: the criterion of M16.4), the colour by the table for the
-- connected character's level at every threshold (the criterion), the ideal range, the order, every filter and their sum,
-- the search, the zones in two languages, the page (chips, sort, search box, `/accord quests <text>`, titles asked only
-- for the rows on screen), the demo and the switch `quests` off.
local function A() return AzerothAccord end
local function L(key) return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")[key] end
local function S() return AzerothAccord.Store end
local function Q() return AzerothAccord.Quests end
local function V() return AzerothAccord.QuestsView end

local ME, BOB, EVE, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-000000FF"
local DEE, ZED = "Player-1-00000DEE", "Player-1-00000D0D"     -- a member who shares nothing; not a member
local NAME = { [BOB] = "Bob", [EVE] = "Eve", [OFF] = "Officer", [ZED] = "Zed", [DEE] = "Dee" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.features = { quests = opts.off ~= true }
		M.player.level = opts.level or 30
		M.guild.Set{ name = "Accord", myRank = 3, officerRanks = 1, members = {
			{ name = "Bob", level = 22, class = "MAGE", rank = 3, guid = BOB, online = true, zone = "Westfall" },
			{ name = "Eve", level = 60, class = "ROGUE", rank = 3, guid = EVE, online = false },
			{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = false },
			{ name = "Dee", level = 30, class = "DRUID", rank = 3, guid = DEE, online = true },
		} }
		M.questlog.Set(opts.log or {})
	end
end

-- A quest entry: { id, level, group, flags, zone index }.
local function q(id, level, opts)
	opts = opts or {}
	return { id, level, opts.g or 0, opts.f or 0, opts.z or 0 }
end

-- The record of `guid` as if it had arrived from that character.
local function share(guid, entries, opts)
	opts = opts or {}
	table.sort(entries, function(a, b) return a[1] < b[1] end)
	local rec = { id = guid, author = guid, rev = opts.rev or 1, time = GetServerTime(), q = entries, zn = opts.zn,
		lc = opts.lc or "enUS", t = opts.t, part = opts.part }
	local ok, why = S():Accept("quests", rec, { sender = NAME[guid], dist = "GUILD" })
	truthy(ok, "the record of " .. NAME[guid] .. ": " .. tostring(why))
	Mock.Advance(2)
end

local function rows() return (Q():Rows()) end
local function row(id)
	for _, r in ipairs(rows()) do if r.id == id then return r end end
	return nil
end
local function ids(list)
	local out = {}
	for _, r in ipairs(list) do out[#out + 1] = r.header and ("[" .. r.header .. "]") or r.id end
	return table.concat(out, ",")
end
local function filtered(state) return ids(Q():Filter(rows(), state)) end

local function open()
	Mock.Slash("/accord quests")
	Mock.Advance(1)
	return A().Shell.views.quests.frame
end

-- The holders panel is the table mode's (issue #383: the detailed mode, the default, opens rows instead).
local function openTable()
	local f = open()
	AzerothAccord.QuestsView:SetMode("table")
	return f
end

-- A title without the chevron of the detailed mode.
local function plainTitle(text) return (tostring(text):gsub("^|T.-|t ", "")) end

local function onScreen(f)
	local out = {}
	for _, r in ipairs(f.table:VisibleRows()) do out[#out + 1] = r.data.header and ("[" .. r.data.header .. "]") or r.data.id end
	return table.concat(out, ",")
end

local function rowFrame(f, id)
	for _, r in ipairs(f.table:VisibleRows()) do if r.data.id == id then return r end end
	return nil
end

local function chip(f, id)
	for _, c in ipairs(f.chips.buttons) do if c.id == id then return c end end
	return nil
end

local function click(frame) frame:GetScript("OnClick")(frame) end

local function type_(text)
	local box = A().Shell.content.bar.search
	box:SetText(text)
	A().Shell:OnSearch(text)
end

---------------------------------------------------------------------------------------------------------------------
describe("one row per quest (SPEC-20 §8.1)", function()
	before_boot(setup())

	it("makes one row counting 2 for two characters with the same quest", function()
		share(BOB, { q(54, 24) })
		share(EVE, { q(54, 24, { f = 4 }) })
		local list = rows()
		eq(#list, 1)
		eq(list[1].id, 54)
		eq(list[1].count, 2)
		eq(list[1].online, 1, "Bob is online, Eve is not")
		eq(list[1].ready, 1)
		falsy(list[1].mine)
		eq(#list[1].holders, 2)
		local by = {}
		for _, h in ipairs(list[1].holders) do by[h.guid] = h end
		eq(by[BOB].level, 22); eq(by[BOB].zone, "Westfall"); truthy(by[BOB].online)
		eq(by[EVE].level, 60); isNil(by[EVE].zone); falsy(by[EVE].online)
		notNil(by[EVE].time)
	end)

	it("counts the own character too, and never a member without a record, an ex-member or a withdrawn log", function()
		Mock.questlog.Set{ { header = "Westfall" }, { 54, "Report to Goldshire", 24 } }
		share(BOB, { q(54, 24), q(60, 20) })
		truthy(A().QuestLog:Publish(true))
		eq(row(54).count, 2)
		truthy(row(54).mine)
		eq(row(54).title, "Report to Goldshire")
		for _, h in ipairs(row(54).holders) do truthy(h.guid ~= DEE, "Dee shares nothing") end
		-- not in the roster: refused, so never a row
		falsy(S():Accept("quests", { id = ZED, author = ZED, rev = 1, time = GetServerTime(), q = { q(61, 20) } },
			{ sender = "Zed", dist = "GUILD" }))
		isNil(row(61))
		-- withdrawn
		truthy(S():Accept("quests", { id = BOB, author = BOB, rev = 2, time = GetServerTime(), del = true },
			{ sender = "Bob", dist = "GUILD" }))
		isNil(row(60))
		eq(row(54).count, 1)
	end)

	it("takes the most frequent level (the lowest of equals), any elite and daily mark, the largest group", function()
		share(BOB, { q(54, 24, { g = 3 }) })
		share(EVE, { q(54, 22, { f = 1, g = 5 }) })
		eq(row(54).level, 22, "equals: the lowest")
		share(OFF, { q(54, 24, { f = 2 }) })
		local r = row(54)
		eq(r.level, 24)
		truthy(r.elite); truthy(r.daily)
		eq(r.group, 5)
		eq(r.count, 3)
		local marks = V().Marks(r)
		eq(#marks, 3)
		eq(marks[1].icon, "star"); eq(marks[2].text, "5"); eq(marks[3].icon, "refresh")
		for _, m in ipairs(marks) do notNil(A().Assets.IconCoords(m.icon), m.icon) end
	end)

	it("orders by characters, then level, then title", function()
		local t = { [1] = "Beta", [2] = "Alpha", [3] = "Gamma", [4] = "Delta" }
		share(BOB, { q(1, 20), q(2, 20), q(3, 10), q(4, 25) }, { t = t })
		share(EVE, { q(4, 25) }, { t = t })
		eq(ids(rows()), "4,3,2,1")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the level and its colour (SPEC-20 §7)", function()
	before_boot(setup{ level = 30 })

	it("shows the ideal range, the quest level plus and minus 2", function()
		deepEq({ Q().Range(24) }, { 22, 26 })
		deepEq({ Q().Range(1) }, { 1, 3 })
		share(BOB, { q(54, 24) })
		eq(V().LevelText(row(54)), "Lv 24, ideal 22–26")
	end)

	it("follows the table for the player's level at every threshold (d = player minus quest)", function()
		local want = { [-9] = "red", [-6] = "red", [-5] = "red", [-4] = "orange", [-3] = "orange", [-2] = "yellow",
			[-1] = "yellow", [0] = "green", [1] = "green", [2] = "green", [3] = "green", [6] = "green", [7] = "gray",
			[20] = "gray" }
		local entries = {}
		for d in pairs(want) do entries[#entries + 1] = q(100 + d, 30 - d) end
		share(BOB, entries)
		for d, colour in pairs(want) do
			eq(row(100 + d).colour, colour, "d = " .. d)
			eq(V().ColourToken(row(100 + d)), "quest-" .. colour)
		end
		eq(select(2, Q().Colour(30, 23)), "trivial"); eq(select(2, Q().Colour(30, 24)), "easy")
		eq(select(2, Q().Colour(30, 27)), "easy"); eq(select(2, Q().Colour(30, 28)), "ideal")
		eq(select(2, Q().Colour(30, 32)), "tough"); eq(select(2, Q().Colour(30, 34)), "hard")
		eq(select(2, Q().Colour(30, 35)), "low")
		isNil(Q().Colour(nil, 20))
		for _, c in ipairs(Q().COLOURS) do
			truthy(L("QUESTS_BAND_" .. c.band:upper()))
			for id in pairs(A().Theme.themes) do truthy(A().Theme.themes[id]["quest-" .. c.colour], id .. " " .. c.colour) end
		end
	end)

	it("follows the player's level when it changes, also on the open page", function()
		share(BOB, { q(54, 31) })
		eq(row(54).colour, "yellow")
		local f = open()
		local cell = rowFrame(f, 54).cells.level
		local function colour() return { cell:GetTextColor() } end
		local function token(name) local r, g, b = A().Theme.Color(name) return { r, g, b, 1 } end
		deepEq(colour(), token("quest-yellow"))
		Mock.player.level = 31
		Mock.Fire("PLAYER_LEVEL_UP", 31)
		Mock.Advance(V().LEVEL_DELAY + 0.1)
		cell = rowFrame(f, 54).cells.level
		deepEq(colour(), token("quest-green"))
	end)

	it("says the band in words in the tooltip", function()
		share(BOB, { q(54, 33, { f = 5, g = 3 }) }, { zn = { "Westfall" } })
		local text = {}
		for _, l in ipairs(V().TipLines(row(54))) do text[#text + 1] = type(l) == "table" and l.text or l end
		text = table.concat(text, "\n")
		contains(text, "Lv 33, ideal 31–35")
		contains(text, "Orange: hard for you")
		contains(text, "Elite")
		contains(text, "Suggested group: 3")
		contains(text, "Characters: 1 (online: 1)")
		contains(text, "Ready to turn in: 1")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("search, filters and zones (SPEC-20 §8.3, §8.4)", function()
	before_boot(setup{ level = 30 })

	local function data()
		Mock.questlog.Set{ { header = "Duskwood" }, { 1, "Own Watch", 30 } }
		truthy(A().QuestLog:Publish(true))
		share(BOB, { q(1, 30), q(2, 20, { z = 1 }), q(3, 29, { f = 1 }) },
			{ zn = { "Westfall" }, t = { [2] = "Harvest Golems", [3] = "Elite Hunt" } })
		share(EVE, { q(4, 33, { g = 5 }), q(5, 28) }, { t = { [4] = "The Deep Vault", [5] = "Old Mill" } })
	end

	it("each filter alone", function()
		data()
		eq(filtered({}), "1,2,5,3,4")
		eq(filtered({ online = true }), "1,2,3", "Eve is offline")
		eq(filtered({ mine = true }), "1")
		eq(filtered({ group = true }), "3,4", "elite or a group of more than one")
		eq(filtered({ suited = true }), "1,5,3", "d from -2 to +2: 33 is 3 above")
		eq(filtered({ hideGray = true }), "1,5,3,4", "20 is gray at 30")
	end)

	it("all of them together have to hold", function()
		data()
		eq(filtered({ online = true, group = true }), "3")
		eq(filtered({ suited = true, group = true, online = true, hideGray = true }), "3")
		eq(filtered({ mine = true, group = true }), "")
		eq(filtered({ search = "hunt", online = true }), "3")
	end)

	it("searches the title shown and the senders' title", function()
		data()
		eq(filtered({ search = "own watch" }), "1")
		eq(filtered({ search = "  VAULT " }), "4")
		Mock.questlog.client[4] = "La Cripta"
		eq(row(4).title, "La Cripta")
		eq(filtered({ search = "cripta" }), "4")
		eq(filtered({ search = "vault" }), "4", "the sender's title still finds it")
		eq(filtered({ search = "nothing like it" }), "")
	end)

	it("groups by zone in alphabetical order, Other last, each zone keeping the order", function()
		share(BOB, { q(1, 30, { z = 1 }), q(2, 20, { z = 2 }), q(3, 25), q(4, 22, { z = 1 }) },
			{ zn = { "Westfall", "Duskwood" } })
		eq(ids(Q().Group(rows())), "[Duskwood],2,[Westfall],4,1,[Other],3")
	end)

	it("takes the own header, else the most frequent in the viewer's language, else of all (Q84)", function()
		share(BOB, { q(1, 30, { z = 1 }), q(2, 30, { z = 1 }) }, { zn = { "Foresta di Elwynn" }, lc = "itIT" })
		share(EVE, { q(1, 30, { z = 1 }), q(2, 30, { z = 1 }) }, { zn = { "Foresta di Elwynn" }, lc = "itIT" })
		eq(row(1).zone, "Foresta di Elwynn", "nobody in this language: the most frequent")
		share(OFF, { q(1, 30, { z = 1 }) }, { zn = { "Elwynn Forest" } })
		eq(row(1).zone, "Elwynn Forest", "one in the viewer's language beats two others")
		eq(row(2).zone, "Foresta di Elwynn")
		Mock.questlog.Set{ { header = "My Header" }, { 1, "Mine", 30 } }
		truthy(A().QuestLog:Publish(true))
		eq(row(1).zone, "My Header")
	end)

	it("remembers the search, the chips and the sort per character, and refuses damaged values", function()
		eq(Q():State().sort.id, "chars"); truthy(Q():State().sort.desc)
		falsy(Q():State().byZone)
		Q():Set("online", true); Q():Set("search", "vault"); Q():Set("sort", { id = "level" })
		local s = Q():State()
		truthy(s.online); eq(s.search, "vault"); eq(s.sort.id, "level"); falsy(s.sort.desc)
		deepEq(A().Config.db.char.questView, { online = true, search = "vault", sort = { id = "level", desc = false } })
		falsy(A().Config:Set("char.questView", { online = "yes" }))
		falsy(A().Config:Set("char.questView", { sort = { id = 3 } }))
		truthy(Q():State().online, "the refused values changed nothing")
		Q():Set("online", false); Q():Set("search", "")
		falsy(Q():State().online); eq(Q():State().search, "")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page", function()
	before_boot(setup{ level = 30 })

	local function data()
		share(BOB, { q(900, 30, { z = 1, f = 1 }), q(901, 20, { z = 2 }) },
			{ zn = { "Westfall", "Duskwood" }, t = { [900] = "Alpha Strike", [901] = "Beta Test" } })
		share(EVE, { q(901, 20, { z = 1 }), q(902, 33) }, { zn = { "Duskwood" }, t = { [902] = "Gamma Ray" } })
	end

	it("is the page quests of the Groups destination, after the group finder", function()
		data()
		local f = open()
		eq(A().Shell.selected, "quests")
		isNil(A().Shell.views.quests.failed)
		eq(A().Shell.DestOf(A().Shell.views.quests), "groups")
		local list = {}
		for _, p in ipairs(A().Shell:PageList("groups")) do list[#list + 1] = p.view end
		eq(table.concat(list, ","), "schedule,groups,quests,rallies,availability", "Schedule first (on since M32.7b); the M18 finder is one page (M18.6)")
		eq(onScreen(f), "901,900,902", "the most characters first")
		eq(rowFrame(f, 901).cells.chars:GetText(), "2")
		truthy(rowFrame(f, 901).dot:IsShown(), "Bob is online")
		falsy(rowFrame(f, 902).dot:IsShown(), "Eve alone: offline")
		eq(plainTitle(rowFrame(f, 900).cells.quest:GetText()), "Alpha Strike")
		truthy(rowFrame(f, 900).marks[1].icon:IsShown())
		falsy(rowFrame(f, 900).marks[2].icon:IsShown())
		eq(rowFrame(f, 900).cells.level:GetText(), "Lv 30, ideal 28–32")
		eq(#Mock.errors, 0)
	end)

	it("says why it is empty", function()
		local f = open()
		eq(f.table.empty:GetText(), L("QUESTS_EMPTY"))
		truthy(f.table.empty:IsShown())
		data()
		type_("zzz")
		eq(f.table.empty:GetText(), L("QUESTS_NO_MATCH"))
	end)

	it("redraws when a record arrives or goes", function()
		local f = open()
		eq(onScreen(f), "")
		data()
		eq(onScreen(f), "901,900,902")
	end)

	it("filters with its chips and remembers them", function()
		data()
		local f = open()
		eq(#f.chips.buttons, 6)
		click(chip(f, "group"))
		truthy(chip(f, "group"):IsSelected())
		eq(onScreen(f), "900")
		truthy(Q():State().group)
		click(chip(f, "group"))
		eq(onScreen(f), "901,900,902")
		click(chip(f, "online"))
		eq(onScreen(f), "901,900")
	end)

	it("groups by zone with a header row each, and a sort keeps the zones in place", function()
		data()
		local f = open()
		click(chip(f, "byZone"))
		eq(onScreen(f), "[Duskwood],901,[Westfall],900,[Other],902")
		f.table:Click("level")
		eq(onScreen(f), "[Duskwood],901,[Westfall],900,[Other],902")
		click(chip(f, "byZone"))
		eq(onScreen(f), "901,900,902", "by level, ascending")
		deepEq(Q():State().sort, { id = "level", desc = false })
	end)

	it("sorts by any column", function()
		data()
		local f = open()
		f.table:Click("quest")
		eq(onScreen(f), "900,901,902")
		f.table:Click("quest")
		eq(onScreen(f), "902,901,900")
	end)

	it("searches from the panel's box and from the command", function()
		data()
		local f = open()
		type_("gamma")
		eq(onScreen(f), "902")
		type_("")
		eq(onScreen(f), "901,900,902")
		Mock.Slash("/accord roster")
		Mock.Slash("/accord quests Beta test")
		Mock.Advance(1)
		eq(onScreen(f), "901")
		eq(A().Shell.content.bar.search:GetText(), "Beta test")
		-- the box is shared: leaving the page takes its text out, coming back puts it in
		Mock.Slash("/accord roster")
		eq(A().Shell.content.bar.search:GetText(), "")
		Mock.Slash("/accord quests")
		eq(A().Shell.content.bar.search:GetText(), "Beta test")
		eq(onScreen(f), "901")
	end)

	it("asks the game only for the titles of the rows on screen, and nothing once closed", function()
		local entries = {}
		for id = 1, 30 do entries[#entries + 1] = q(id, 30) end
		share(BOB, entries)
		eq(#Mock.questlog.requested, 0, "no page, nothing asked")
		local f = open()
		local visible = {}
		for _, r in ipairs(f.table:VisibleRows()) do visible[r.data.id] = true end
		truthy(#f.table:VisibleRows() < 20, "the page shows a part of the quests")
		eq(#Mock.questlog.requested, #f.table:VisibleRows())
		for _, id in ipairs(Mock.questlog.requested) do truthy(visible[id], "asked off screen: " .. id) end
		isNil(visible[30])
		Mock.Advance(61)   -- the minute's limit of requests (SPEC-20 §6.3) is free again
		f.table:SetOffset(30)
		local asked = {}
		for _, id in ipairs(Mock.questlog.requested) do
			isNil(asked[id], "once per quest: " .. id)
			asked[id] = true
		end
		truthy(asked[30], "scrolled into view")
		Mock.questlog.Load(30, "The game's title")
		Mock.Advance(1)
		eq(plainTitle(rowFrame(f, 30).cells.quest:GetText()), "The game's title")
		Mock.Advance(120)
		A().Window:Close()
		local before = #Mock.questlog.requested
		share(OFF, { q(950, 30) })
		Mock.Advance(120)
		eq(#Mock.questlog.requested, before)
	end)

	it("opens a panel on a click only when there is one (the hook of QuestsView:SetPanel)", function()
		data()
		local f = open()
		local panel = V().panel
		eq(panel, A().QuestHolders)
		V():SetMode("table")
		V():SetPanel(nil)
		click(rowFrame(f, 900))
		isNil(V().selected)
		local seen = {}
		V():SetPanel({ Show = function(_, r) seen[#seen + 1] = r.id end, Hide = function() seen[#seen + 1] = "hidden" end })
		click(rowFrame(f, 900))
		eq(V().selected, 900)
		eq(seen[#seen], 900)
		click(rowFrame(f, 900))
		isNil(V().selected)
		eq(seen[#seen], "hidden")
		V():SetPanel(panel)
	end)

	it("draws in the three themes", function()
		data()
		open()
		for _, id in ipairs(A().Theme.ORDER) do
			truthy(A().Theme.Apply(id), id)
			V():Redraw()
		end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the holders panel (SPEC-20 §9)", function()
	before_boot(setup{ level = 30 })

	local function P() return A().QuestHolders end

	local function data()
		share(EVE, { q(54, 31, { f = 4 }) }, { t = { [54] = "Report to Goldshire" }, part = 1 })
		Mock.Advance(3 * 3600)
		share(BOB, { q(54, 31, { f = 8 }) }, { t = { [54] = "Report to Goldshire" } })
		share(DEE, { q(54, 31) })
		Mock.questlog.Set{ { header = "Westfall" }, { 54, "Report to Goldshire", 31 } }
		truthy(A().QuestLog:Publish(true))
	end

	local function openPanel()
		data()
		local f = openTable()
		click(rowFrame(f, 54))
		truthy(P():IsShown())
		return f
	end

	local function holder(guid)
		for _, r in ipairs(P().description.rows) do if r.guid == guid then return r end end
		return nil
	end

	local function line(guid)
		for _, r in ipairs(P().frame.rows) do if r:IsShown() and r.guid == guid then return r end end
		return nil
	end

	it("has one row per character, online first, then the level closest to the player's, then the name", function()
		openPanel()
		local d = P().description
		eq(d.title, "Report to Goldshire")
		eq(d.subtitle, "Lv 31, ideal 29–33")
		local order = {}
		for i, r in ipairs(d.rows) do order[i] = r.guid end
		eq(table.concat(order, ","), table.concat({ DEE, ME, BOB, EVE }, ","))
		eq(holder(BOB).levelToken, "quest-red", "the colour of that character's level")
		eq(holder(EVE).levelToken, "quest-gray")
		eq(holder(BOB).status, "Online · Westfall")
		eq(holder(BOB).className, A().Roster.ClassName("MAGE"))
		truthy(holder(BOB).failed); falsy(holder(BOB).ready)
		truthy(holder(EVE).ready); truthy(holder(EVE).part)
		eq(line(EVE).mark:GetText(), L("QUESTS_HOLDER_READY"))
		eq(line(EVE).part:GetText(), L("QUESTS_HOLDER_PART"))
		eq(line(BOB).level:GetText(), "Level 22")
		eq(line(BOB).name:GetText(), "Bob")
		eq(#Mock.errors, 0)
	end)

	it("shows the age of the data of an offline character, and now for an online one", function()
		openPanel()
		eq(holder(EVE).status, "Offline")
		eq(holder(EVE).age, A().Provenance.AgeText(3 * 3600))
		eq(line(EVE).prov.text:GetText(), A().Provenance.AgeText(3 * 3600))
		eq(holder(BOB).age, L("AGO_NOW"))
		eq(line(BOB).prov.text:GetText(), L("AGO_NOW"))
		Mock.Advance(3600)
		eq(line(EVE).prov.text:GetText(), A().Provenance.AgeText(4 * 3600), "the ages move on")
	end)

	it("offers Invite only for online characters, never for itself, and Whisper to everybody else", function()
		openPanel()
		truthy(holder(BOB).invite); truthy(holder(DEE).invite)
		falsy(holder(EVE).invite, "offline"); falsy(holder(ME).invite, "the own character")
		truthy(line(BOB).invite:IsShown()); falsy(line(EVE).invite:IsShown()); falsy(line(ME).invite:IsShown())
		truthy(holder(EVE).whisper); truthy(line(EVE).whisper:IsShown())
		falsy(line(ME).whisper:IsShown())
		falsy(P():Invite(EVE)); falsy(P():Invite(ME))
		eq(#Mock.group.invites, 0, "nothing without a click on an online character")
		click(line(BOB).invite)
		deepEq(Mock.group.invites, { "Bob" })
		eq(said(P().frame.message), L("NEW_INVITED"):format("Bob"))
	end)

	it("offers no Invite for who is already in the group, nor during combat", function()
		openPanel()
		Mock.group.Set{ members = { { name = "Bob", guid = BOB } } }
		falsy(holder(BOB).invite); truthy(holder(DEE).invite)
		falsy(P():Invite(BOB))
		Mock.Fire("PLAYER_REGEN_DISABLED")
		falsy(holder(DEE).invite); falsy(line(DEE).invite:IsShown())
		falsy(P():Invite(DEE))
		eq(said(P().frame.message), L("QUESTS_INVITE_COMBAT"))
		eq(#Mock.group.invites, 0)
		Mock.Fire("PLAYER_REGEN_ENABLED")
		truthy(holder(DEE).invite)
		Mock.group.notLeader = true
		falsy(P():Invite(DEE))
		eq(said(P().frame.message), L("GRP_ERR_LEADER"))
		eq(#Mock.group.invites, 0)
		Mock.group.notLeader = nil
		Mock.group.Leave()
		truthy(holder(BOB).invite)
	end)

	it("opens a whisper on the click, with the spelling the transport knows, and sends nothing", function()
		openPanel()
		local opened = {}
		local real = A().Compat.Chat.OpenWhisper
		A().Compat.Chat.OpenWhisper = function(name, text) opened[#opened + 1] = name .. "|" .. text return true end
		local sent = #Mock.chat.sent
		click(line(EVE).whisper)
		A().Compat.Chat.OpenWhisper = real
		deepEq(opened, { "Eve|" })
		eq(#Mock.chat.sent, sent)
		falsy(P():Whisper(ME))
	end)

	it("closes on a second click, on its close button and when the quest goes", function()
		local f = openPanel()
		click(rowFrame(f, 54))
		falsy(P():IsShown()); isNil(V().selected)
		click(rowFrame(f, 54))
		click(P().frame.close)
		falsy(P():IsShown()); isNil(V().selected)
		click(rowFrame(f, 54))
		V():Search("nothing like it")
		falsy(P():IsShown()); isNil(V().selected)
	end)

	-- The M18 finder (on since M18.6): Find a group fills Create group, in the right half of the one Groups page.
	local function create() return A().GroupsView.frame.holders.list.panel.create end

	it("fills the group finder with the kind quest and the quest's name, and posts nothing", function()
		openPanel()
		truthy(P().frame.find:IsShown())
		click(P().frame.find)
		Mock.Advance(1)
		eq(A().Shell.selected, "groups")
		eq(A().GroupsView.pageId, "list")
		eq(A().GroupsView.form.kind, "quest")
		eq(create().activity.typed:GetText(), "Report to Goldshire")
		eq(#A().Groups:List(), 0)
		eq(#Mock.errors, 0)
	end)

	it("composes over a listed group without changing it, and gives the group back after", function()
		data()
		truthy(A().Groups:Post{ kind = "farm", act = "Herbs", role = A().Groups.ClassRoles()[1] })
		Mock.Advance(1)
		local f = openTable()
		click(rowFrame(f, 54))
		click(P().frame.find)
		Mock.Advance(1)
		eq(A().GroupsView.form.kind, "quest")
		eq(create().activity.typed:GetText(), "Report to Goldshire")
		truthy(create().cancel:IsShown(), "Cancel goes back to the listed group")
		A().Bus:Emit("ROSTER_UPDATED")
		eq(create().activity.typed:GetText(), "Report to Goldshire")
		eq(A().GroupsModel.Own().act, "Herbs")
		click(create().cancel)
		eq(A().GroupsModel.Own().act, "Herbs")
		eq(#Mock.errors, 0)
	end)

	it("has no Find a group button without the switch groups", function()
		data()
		A().Features.groups = false
		local f = openTable()
		click(rowFrame(f, 54))
		falsy(P().description.canFind)
		falsy(P().frame.find:IsShown())
	end)

	it("sits beside the table in a wide guild panel and over it in a narrow one", function()
		local Card = A().MemberCard
		Card.DETACH = false
		local f = openPanel()
		f:SetSize(900, 500)
		V():Redraw()
		falsy(P().narrow); eq(P():Inset(), Card.WIDTH + 8)
		f:SetSize(600, 500)
		V():Redraw()
		truthy(P().narrow); eq(P():Inset(), 0)
		truthy(P().frame.back:IsShown())
		click(P().frame.back)
		falsy(P():IsShown())
		Card.DETACH = true
	end)

	it("draws in the three themes", function()
		openPanel()
		for _, id in ipairs(A().Theme.ORDER) do
			truthy(A().Theme.Apply(id), id)
			V():Redraw()
		end
		eq(#Mock.errors, 0)
	end)

	-- issue #383: the characters inside the table
	local function children(f)
		local out = {}
		for _, r in ipairs(f.table:VisibleRows()) do
			if r.data.holder then out[#out + 1] = r.data.holder.guid
			elseif r.data.footer then out[#out + 1] = "footer" end
		end
		return out
	end

	it("opens a quest under its row in the detailed mode, one at a time, with no panel", function()
		data()
		share(BOB, { q(54, 31, { f = 8 }), q(60, 20) }, { t = { [54] = "Report to Goldshire", [60] = "Other Quest" } })
		local f = open()
		eq(V().Mode(), "detail", "the default")
		eq(f.mode.active, "detail")
		contains(rowFrame(f, 54).cells.quest:GetText(), "Report to Goldshire")
		click(rowFrame(f, 54))
		falsy(P():IsShown(), "no panel in the detailed mode")
		eq(V().open, 54)
		eq(table.concat(children(f), ","), table.concat({ DEE, ME, BOB, EVE, "footer" }, ","))
		truthy(rowFrame(f, 54).selection:IsShown())
		local bob
		for _, r in ipairs(f.table:VisibleRows()) do if r.data.holder and r.data.holder.guid == BOB then bob = r end end
		eq(bob.child.name:GetText(), "Bob")
		truthy(bob.child.invite:IsShown()); truthy(bob.child.whisper:IsShown())
		click(bob.child.invite)
		deepEq(Mock.group.invites, { "Bob" })
		click(rowFrame(f, 60))
		eq(V().open, 60, "opening another quest closes the first")
		local seen = children(f)
		eq(#seen, 2, "Bob and the footer")
		click(rowFrame(f, 60))
		isNil(V().open)
		eq(#children(f), 0)
		eq(#Mock.errors, 0)
	end)

	it("keeps the open quest's rows under it when the table is sorted", function()
		data()
		local f = open()
		click(rowFrame(f, 54))
		f.table:SortBy("level", true)
		local rows = f.table:VisibleRows()
		eq(rows[1].data.id, 54)
		truthy(rows[2].data.holder ~= nil)
	end)

	it("switches to the table with its panel, and remembers it for the character", function()
		data()
		local f = open()
		click(rowFrame(f, 54))
		V():SetMode("table")
		isNil(V().open)
		eq(#children(f), 0)
		truthy(A().Quests:State().tableMode)
		click(rowFrame(f, 54))
		truthy(P():IsShown())
		V():SetMode("detail")
		falsy(P():IsShown())
		falsy(A().Quests:State().tableMode)
	end)

	it("fills the whole Create group form from the footer's Find a group: only Create is left", function()
		data()
		local f = open()
		click(rowFrame(f, 54))
		local footer
		for _, r in ipairs(f.table:VisibleRows()) do if r.data.footer then footer = r end end
		notNil(footer)
		truthy(footer.child.find:IsShown())
		eq(footer.child.note:GetText(), L("QUESTS_HOLDER_PART"), "Eve's log has a collapsed header")
		click(footer.child.find)
		Mock.Advance(1)
		eq(A().Shell.selected, "groups")
		local form = A().GroupsView.form
		eq(form.kind, "quest")
		eq(form.min, "29"); eq(form.max, "33")
		eq(create().activity.typed:GetText(), "Report to Goldshire")
		truthy(create().submit:IsEnabled(), "Create can be pressed at once")
		eq(#A().Groups:List(), 0, "nothing posted")
		eq(#Mock.errors, 0)
	end)

	it("gives every filter its icon and the switch its place in the row", function()
		local f = open()
		for _, c in ipairs(f.chips.buttons) do
			notNil(c.icon, c.id)
			eq(c.iconName, V().CHIP_ICONS[c.id])
		end
		truthy(f.mode:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("demo mode", function()
	before_boot(function(M) M.features = { quests = true } end)

	it("fills the page with the invented logs, which keep the rules, and asks the game nothing", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		local f = open()
		isNil(A().Shell.views.quests.failed)
		local list = rows()
		truthy(#list >= 6, "quests")
		truthy(list[1].count >= 4, "quests in common")
		local seen, elite, daily, ready = {}, false, false, false
		for _, r in ipairs(list) do
			seen[r.colour] = true
			elite, daily, ready = elite or r.elite, daily or r.daily, ready or r.ready > 0
			eq(r.from, "sender", r.title)
		end
		for _, c in ipairs({ "gray", "green", "yellow", "orange", "red" }) do truthy(seen[c], c) end
		truthy(elite and daily and ready)
		local demo, n = A().DemoData.Build(A().Compat.ServerTime()), 0
		for id, rec in pairs(demo.quests) do
			local ok, why = A().QuestLog.ValidRecord(rec)
			truthy(ok, id .. ": " .. tostring(why))
			n = n + 1
		end
		eq(n, 10)
		truthy(#f.table:VisibleRows() > 0)
		eq(#Mock.questlog.requested, 0)
		eq(#Mock.chat.sent, 0)
		Mock.Slash("/accord demo")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch quests off", function()
	before_boot(setup{ off = true })

	it("has no page and no command, and no rows", function()
		Mock.Slash("/accord help")
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("/accord quests", 1, true))
		Mock.Slash("/accord quests")
		contains(table.concat(Mock.PlainOutput(), "\n"), "Unknown command 'quests'")
		isNil(V().frame)
		Mock.Slash("/accord")
		for _, v in ipairs(A().Shell:ViewList()) do truthy(v.id ~= "quests") end
		falsy(A().Shell:OpenView("quests"))
		eq(#rows(), 0)
	end)
end)
