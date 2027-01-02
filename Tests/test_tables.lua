-- Sortable tables everywhere and the roster's role icon (M13.8; docs/specs/ui-style.md §9.9): the sort the DataTable
-- remembers, the rows without a sort key, nested rows, the "Sort by" menu, the sheet of lines and tables, the role mark
-- from a member's talents (M40.1).
local function A() return AzerothAccord end
local function W() return AzerothAccord.Widgets end

local function cells(t, id)
	local out = {}
	for _, r in ipairs(t.rows) do if r:IsShown() then out[#out + 1] = r.cells[id]:GetText() end end
	return out
end

local function columns()
	return {
		{ id = "name", title = "Name", flex = 1, text = function(d) return d.name end },
		{ id = "n", title = "N", width = 60, value = function(d) return d.n end,
			text = function(d) return d.n and tostring(d.n) or "-" end },
		{ id = "action", title = "", width = 60, sortable = false, text = function() return "" end },
	}
end

local function made(opts)
	local t = W().DataTable(UIParent, columns(), opts)
	t:SetSize(400, 300)
	return t
end

local data = { { name = "b", n = 2 }, { name = "none" }, { name = "C", n = 1 }, { name = "a", n = 3 } }

describe("a sortable table", function()
	it("sorts ascending then descending, the rows without a key last both ways; an action column has no click", function()
		local t = made({})
		t:SetData(data)
		t.heads[2]:Click()
		deepEq(cells(t, "name"), { "C", "b", "a", "none" })
		truthy(t.heads[2].arrow:IsShown())
		t.heads[2]:Click()
		deepEq(cells(t, "name"), { "a", "b", "C", "none" })
		t.heads[1]:Click()
		deepEq(cells(t, "name"), { "a", "b", "C", "none" }, "texts without case")
		isNil(t.heads[3]:GetScript("OnClick"))
	end)

	it("remembers the choice for the character, over the first order the caller gave", function()
		local t = made({ memory = "test.table", sort = { id = "name" } })
		t:SetData(data)
		deepEq({ t:GetSort() }, { "name", false })
		t.heads[2]:Click(); t.heads[2]:Click()
		deepEq(A().Config:Get("char.ui.tableSort")["test.table"], { id = "n", desc = true })
		local again = made({ memory = "test.table", sort = { id = "name" } })
		again:SetData(data)
		deepEq({ again:GetSort() }, { "n", true })
		deepEq(cells(again, "name"), { "a", "b", "C", "none" })
		falsy(A().Config:Set("char.ui.tableSort", { x = "name" }), "a bad shape is refused")
	end)

	it("keeps nested rows under their parent", function()
		local t = made({ level = function(d) return d.level end })
		t:SetData({ { name = "z", level = 0 }, { name = "y", level = 1 }, { name = "x", level = 1 },
			{ name = "m", level = 0 }, { name = "q", level = 1 } })
		t.heads[1]:Click()
		deepEq(cells(t, "name"), { "m", "q", "z", "x", "y" })
	end)
end)

describe("the Sort by menu", function()
	it("sorts ascending on a choice, descending on the same one again, and remembers it", function()
		local got = {}
		local items = { { id = "order", text = "Order" }, { id = "title", text = "Title" } }
		local m = W().SortMenu(UIParent, { label = "Sort by: %s", items = items, memory = "test.menu",
			onChange = function(id, desc) got = { id, desc } end })
		deepEq({ m:Get() }, { "order", false })
		eq(m:GetLabel(), "Sort by: Order")
		m:Click()
		eq(#W().Menu.frame.items, 2)
		W().Menu.frame.rows[2]:Click()
		deepEq(got, { "title", false })
		eq(m:GetLabel(), "Sort by: Title")
		m:Choose("title")
		deepEq(got, { "title", true })
		local again = W().SortMenu(UIParent, { label = "%s", items = items, memory = "test.menu" })
		deepEq({ again:Get() }, { "title", true })
		falsy(again:Choose("nothing"))
	end)
end)

describe("the sheet of lines and tables", function()
	local function sheet()
		local s = W().Sheet(UIParent, { rowHeight = 20, defaultRows = 12, tables = {
			people = { memory = "test.sheet", columns = { { id = "name", title = "Name", flex = 1 } } } } })
		s:SetSize(300, 160)
		return s
	end
	local function lines(n)
		local out = { { text = "Title" } }
		for i = 1, n do out[#out + 1] = { table = "people", cells = { name = "P" .. (n - i + 1) } } end
		out[#out + 1] = { text = "End" }
		return out
	end

	it("draws the text lines and the table lines as a table with its header", function()
		local s = sheet()
		s:SetLines(lines(2))
		eq(s.lines[1]:GetText(), "Title")
		eq(s.lines[2]:GetText(), "End")
		local t = s:Table("people")
		deepEq(cells(t, "name"), { "P2", "P1" })
		t.heads[1]:Click()
		deepEq(cells(s:Table("people"), "name"), { "P1", "P2" })
	end)

	it("scrolls through the rows of a long table, in its order, up to the last line", function()
		local s = sheet()
		s:SetLines(lines(9))
		deepEq(cells(s:Table("people"), "name"), { "P9", "P8", "P7" })
		truthy(s:Scroll(3))
		deepEq(cells(s:Table("people"), "name"), { "P7", "P6", "P5" })
		s:Table("people").heads[1]:Click()
		deepEq(cells(s:Table("people"), "name"), { "P3", "P4", "P5" })
		s:Scroll(100)
		eq(s.offset, s:MaxOffset())
		local last
		for _, fs in ipairs(s.lines) do if fs:IsShown() then last = fs:GetText() end end
		eq(last, "End")
		s:Scroll(-100)
		eq(s.offset, 0)
	end)
end)

describe("the roster's role mark", function()
	local TANK, HEAL, NONE = "Player-1-00000001", "Player-1-00000002", "Player-1-00000003"

	-- What the clients of the members say: the field `ri` of their own record (Data/RoleIcons.lua).
	local function says(guid, ri)
		A().Store:Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = 1, token = "T" .. guid:sub(-3), chars = { { guid = guid } }, ri = ri }
		A().Accounts:MarkDirty()
	end

	local function open(heal)
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aaa", class = "WARRIOR", rank = 3, guid = TANK, note = "main healer" },
			{ name = "Bbb", class = "PRIEST", rank = 3, guid = HEAL },
			{ name = "Ccc", class = "MAGE", rank = 3, guid = NONE, note = "Tank / alt" },
		} }
		says(TANK, "t") says(HEAL, heal or "h")
		Mock.Slash("/accord roster")
		Mock.Advance(1)
	end

	local function rowOf(guid)
		for _, r in ipairs(A().RosterView.frame.table.rows) do
			if r:IsShown() and r.data.entry.guid == guid then return r end
		end
	end
	local function cell(name) return { A().Assets.IconCoords(name, true) } end

	it("is the role icon in the class colour, or the class square without a role; the public note is not read", function()
		RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, PRIEST = { r = 1, g = 1, b = 1 },
			MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
		open()
		local tank, heal, none = rowOf(TANK), rowOf(HEAL), rowOf(NONE)
		truthy(tank.role:IsShown()); falsy(tank.role.second:IsShown()); falsy(tank.mark:IsShown())
		deepEq(Mock.Look(tank.role).texCoord, cell("role_tank"))
		deepEq(Mock.Look(heal.role).texCoord, cell("role_healer"))
		local c = RAID_CLASS_COLORS.WARRIOR
		near((tank.role:GetVertexColor()), c.r, 1e-6)
		falsy(none.role:IsShown()); truthy(none.mark:IsShown())
		isNil(A().RosterModel.RoleIcons(A().Roster:ByGUID(NONE)))
		isNil(A().Roster.RoleFromNote)
	end)

	it("is two icons for two sets of talents, and the name starts after them, in a narrow window too", function()
		open("hc")
		local View = A().RosterView
		local function nameAt(row)
			local _, _, _, x = row.cells[1]:GetPoint(1)
			return x
		end
		local function check(what)
			local two, one = rowOf(HEAL), rowOf(TANK)
			truthy(two.role:IsShown()) truthy(two.role.second:IsShown())
			deepEq(Mock.Look(two.role).texCoord, cell("role_healer")) deepEq(Mock.Look(two.role.second).texCoord, cell("role_caster"))
			eq(nameAt(two) - nameAt(one), View.ROLE_ICON + View.ROLE_GAP, what)
			local _, _, _, x = two.role:GetPoint(1)
			truthy(nameAt(two) >= x + 2 * View.ROLE_ICON + View.ROLE_GAP, what .. ": the name is not under an icon")
			truthy(two.cells[1]:GetWidth() >= 60, what .. ": room for the name: " .. two.cells[1]:GetWidth())
		end
		check("wide")
		-- the smallest window less the rail and the paddings, then beside the member card at its narrowest
		for _, w in ipairs({ A().Window.MIN_WIDTH - 112, 462 }) do
			View.frame.table:SetWidth(w)
			View.frame.table:Layout()
			View:Changed()
			check("at " .. w)
		end
	end)

	it("is the same icons on the member card, the square without a role", function()
		open("hc")
		local Card = A().MemberCard
		rowOf(TANK):Click()
		truthy(Card.frame.role:IsShown()); falsy(Card.frame.role.second:IsShown()); falsy(Card.frame.mark:IsShown())
		deepEq(Mock.Look(Card.frame.role).texCoord, cell("role_tank"))
		eq(Card.frame.indent, Card.INDENT)
		rowOf(HEAL):Click()
		truthy(Card.frame.role.second:IsShown())
		deepEq(Mock.Look(Card.frame.role.second).texCoord, cell("role_caster"))
		truthy(Card.frame.indent > Card.INDENT, "the title leaves room for the second icon")
		rowOf(NONE):Click()
		falsy(Card.frame.role:IsShown()); falsy(Card.frame.role.second:IsShown()); truthy(Card.frame.mark:IsShown())
	end)

	it("is said in words by the card and the tooltip, for each of the five icons", function()
		open("hc")
		local Model, R = A().RosterModel, A().Roster
		eq(Model.RoleLine(R:ByGUID(HEAL)), "Role: healer, caster dps (from the talents)")
		isNil(Model.RoleLine(R:ByGUID(NONE)))
		local found = false
		for _, l in ipairs(A().MemberCard.Describe(R:ByGUID(HEAL)).sections[1].lines) do
			if l.text == "Role: healer, caster dps (from the talents)" then found = true end
		end
		truthy(found)
		for letter, words in pairs({ t = "tank", h = "healer", m = "melee dps", r = "ranged dps", c = "caster dps" }) do
			says(TANK, letter)
			eq(Model.RoleLine(R:ByGUID(TANK)), ("Role: %s (from the talents)"):format(words))
			truthy(A().Assets.IconCoords(A().Assets.talentIcons[Model.RoleIcons(R:ByGUID(TANK))[1]]), letter)
		end
	end)

	it("the Role filter finds a member with two roles under both, and nobody without one", function()
		open("hc")
		local m = A().RosterModel.new()
		local function names(role)
			local out = {}
			m:SetFilter("role", role)
			for _, row in ipairs(m:Rows()) do out[#out + 1] = row.entry.short or row.entry.name end
			table.sort(out)
			return table.concat(out, " ")
		end
		eq(names("healer"), "Bbb") eq(names("damage"), "Bbb") eq(names("tank"), "Aaa")
		says(HEAL, "m") eq(names("damage"), "Bbb") eq(names("healer"), "")
	end)

	it("does not take the declaration of the season as a second source", function()
		open()
		A().Season.Source = function() return "accord" end
		A().Season.Enabled = function() return true end
		A().Store:Records("season")["E:1:" .. NONE] = { id = "E:1:" .. NONE, ms1 = { spec = "FROST", role = "ranged" } }
		isNil(A().RosterModel.RoleIcons(A().Roster:ByGUID(NONE)))
		truthy(A().RosterModel.MainSpec(A().Roster:ByGUID(NONE), { n = 1 }), "the column Main spec still reads it")
	end)
end)

-- Every header of every table the views show, with the invented guild of demo mode and every switch on: it sorts both
-- ways without an error (the sort keys are read only on a click).
describe("every table of every view", function()
	before_boot(function(M)
		M.features = { season = true, raid = true, actions = true, groups = true, census = true, recruit = true, econ = true }
	end)

	local function walk(frame, visit)
		if not frame:IsShown() then return end
		visit(frame)
		for _, child in ipairs({ frame:GetChildren() }) do walk(child, visit) end
	end

	local seen = {}
	local function clickAll(frame, where)
		local tables = {}
		walk(frame, function(f) if f.SortBy and f.heads then tables[#tables + 1] = f end end)
		for _, t in ipairs(tables) do
			seen[t] = true
			for _, b in ipairs(t.heads) do
				if b:IsShown() and b:GetScript("OnClick") then
					b:Click()
					b:Click()
					eq(#Mock.errors, 0, where .. ": " .. tostring(b.col.id) .. " " .. tostring(Mock.errors[1] and Mock.errors[1].message))
				end
			end
		end
	end

	it("sorts by every column, both ways", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		local function open(id)
			truthy(A().Shell:OpenView(id), id .. " opens")
			Mock.Advance(2)
			return A().Shell.views[id].frame
		end
		for _, view in ipairs(A().Shell:ViewList()) do clickAll(open(view.id), view.id) end
		local function pages(id, list, show)
			local frame = open(id)
			for _, page in ipairs(list) do
				show(page)
				Mock.Advance(2)
				clickAll(frame, id .. "/" .. page)
			end
		end
		local function ids(defs)
			local out = {}
			for key, def in pairs(defs) do out[#out + 1] = type(def) == "table" and def.id or key end
			table.sort(out)
			return out
		end
		pages("groups", { "list", "form", "mine" }, function(p) A().GroupsView:ShowPage(p) end)
		pages("actions", ids(A().ActionsView.pages), function(p) A().ActionsView:ShowPage(p) end)
		pages("officers", ids(A().OfficersView.pages), function(p) A().OfficersView:ShowPage(p) end)
		pages("bank", ids(A().BankView.modes), function(p) A().BankView:SetMode(p) end)
		pages("market", ids(A().MarketView.modes), function(p) A().MarketView:SetMode(p) end)
		pages("reputation", ids(A().ReputationView.modes), function(p) A().ReputationView:SetMode(p) end)
		pages("professions", { "catalogue", "craft" }, function(p) A().RecipeView:SetMode(p) end)
		A().OfficersView:OpenReview()
		local d = A().OfficersView.reviewDialog
		for step = 1, 3 do
			A().OfficersView:ReviewStep(step)
			clickAll(d, "review " .. step)
		end
		d:Hide()
		local n = 0
		for _ in pairs(seen) do n = n + 1 end
		truthy(n >= 25, "tables walked: " .. n)
		T.log("tables walked: " .. n)
	end)
end)

describe("a table that gets more columns", function()
	-- Found in game (Personal > Progress, 2026-12-01): SetColumns with more columns, then Layout asks the table's width,
	-- the client lays the window out and fires OnSizeChanged at once; the pool grew and the new rows were placed with
	-- the positions of the old, shorter set of columns ("attempt to index local 'pos'").
	it("grows its pool while it measures itself without placing cells on old positions", function()
		local t = W().DataTable(UIParent, { columns()[1] }, { pool = 2 })
		t:SetSize(400, 300)
		local getWidth = t.GetWidth
		t.GetWidth = function(self)
			t.GetWidth = nil
			t.list.GetHeight = function() return 20 * 30 end
			t:GetScript("OnSizeChanged")(t)
			return getWidth(self)
		end
		t:SetColumns(columns())
		truthy(#t.rows > 2, "the pool grew")
		t:SetData(data)
		for _, r in ipairs(t.rows) do eq(#r.cells, 3) end
	end)
end)
