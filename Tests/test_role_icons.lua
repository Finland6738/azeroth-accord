-- The filled icons of the Groups pages and the one set of role icons (ui-style §9.10, owner, 2026-11-29). The scan of
-- the code for other role pictures is tools/check_addon.py (the tests have no `io`).

local function A() return AzerothAccord end
local function Assets() return A().Assets end

local THREE = { role_tank = true, role_healer = true, role_damage = true }

local function filled(name) return { Assets().IconCoords(name, true) } end
local function outlined(glyph) return { Assets().IconCoords(Assets().iconNames[glyph] or glyph) } end
local function differs(a, b) return a[1] ~= b[1] or a[3] ~= b[3] end

-- the pixels of a cell, as an inline texture escape writes them
local function pixels(coords)
	local sheet = Assets().textures.icons
	return (":%d:%d:%d:%d"):format(coords[1] * sheet.w, coords[2] * sheet.w, coords[3] * sheet.h, coords[4] * sheet.h)
end

describe("the icons of the Groups pages are filled (ui-style §9.10)", function()
	it("has a filled cell for every kind of group, every mark of a quest and the dot", function()
		local names = {}
		for _, name in pairs(A().GroupsModel.KIND_ICON) do names[#names + 1] = name end
		for _, name in pairs(A().QuestsView.ICONS) do names[#names + 1] = name end
		names[#names + 1] = "dot"
		truthy(#names >= 13)
		for _, name in ipairs(names) do
			-- "sword" is a name, "swords" its glyph: compare with the outlined cell of the same glyph
			truthy(differs(filled(name), { Assets().IconCoords(name, false) }), name .. " has a filled variant")
		end
	end)

	it("draws the kind of a listing with the filled icon, in the colour of the text", function()
		local Model, Th = A().GroupsModel, A().Theme
		for kind, name in pairs(Model.KIND_ICON) do
			local text = Model.Text({ rec = { kind = kind } }, "kind")
			contains(text, pixels(filled(name)), kind)
			local r = Th.Color("text-1")
			contains(text, (":%d:"):format(math.floor(r * 255 + 0.5)), kind)
		end
	end)
end)

describe("one set of role icons (ui-style §9.10)", function()
	it("maps every way the data names a role to the three icons of the Roster", function()
		local expected = { tank = "role_tank", TANK = "role_tank", t = "role_tank", healer = "role_healer",
			HEALER = "role_healer", h = "role_healer", damage = "role_damage", DAMAGER = "role_damage", d = "role_damage",
			dps = "role_damage", melee = "role_damage", ranged = "role_damage" }
		for role, name in pairs(expected) do
			eq(Assets().RoleIcon(role), name, role)
			truthy(THREE[Assets().RoleIcon(role)], role)
			contains(Assets().RoleText(role), pixels(filled(name)), role)
		end
		for _, role in ipairs(A().Specs.ROLES) do truthy(THREE[Assets().RoleIcon(role)], role) end
		for _, role in ipairs(A().Groups.ROLES) do truthy(THREE[Assets().RoleIcon(role)], role) end
		isNil(Assets().RoleIcon("mage")); isNil(Assets().RoleIcon(nil))
	end)

	it("answers the filled cell for a role's icon, asked filled or not", function()
		for name in pairs(THREE) do
			deepEq({ Assets().IconCoords(name) }, filled(name), name)
			deepEq({ Assets().IconCoords(name, false) }, filled(name), name)
			truthy(differs(filled(name), outlined(Assets().iconNames[name])), name)
		end
	end)

	it("shows them in the group finder: the roles wanted, in words too, and an applicant", function()
		local Model = A().GroupsModel
		local short = Model.RolesText({ t = 1, h = 2, d = 3 })
		local words = Model.RolesWords({ t = 1, h = 2, d = 3 })
		for _, text in ipairs({ short, words, Model.ApplicantText({ role = "t" }, "role")
			.. Model.ApplicantText({ role = "h" }, "role") .. Model.ApplicantText({ role = "d" }, "role") }) do
			for name in pairs(THREE) do contains(text, pixels(filled(name)), name) end
		end
		contains(words, "Healer 2")
	end)

	it("shows them where a season role or a role of FDCP is written", function()
		local pick = A().SeasonView.PickText({ spec = "HOLY", role = "healer" })
		contains(pick, pixels(filled("role_healer")))
		contains(pick, "healer")
		local line = A().RaidView.MemberLine({ name = "Ann", role = "DAMAGER" })
		contains(line.text, pixels(filled("role_damage")))
		contains(line.cells.role, pixels(filled("role_damage")))
		falsy(line.keys.role:find("|T", 1, true), "the table sorts by the word")
	end)
end)

describe("an icon the atlas does not have", function()
	it("leaves the texture empty and raises nothing", function()
		local parent = CreateFrame("Frame", nil, UIParent)
		local icon = A().Widgets.Icon(parent, "no_such_icon", 20, "text-1")
		deepEq(Mock.Look(icon).texCoord, { 0, 0, 0, 0 })
		falsy(Assets().SetIcon(icon, "no_such_icon", true))
		truthy(Assets().SetIcon(icon, "check", true))   -- no filled cell: the outlined one
		deepEq(Mock.Look(icon).texCoord, { Assets().IconCoords("check") })
		falsy(Assets().SetIcon(icon, nil))
		local button = A().Widgets.IconButton(parent, { icon = "no_such_icon" })
		button:SetIcon("still_missing")
		local tabs = A().Widgets.Tabs(parent, { { id = "a", text = "A", icon = "no_such_icon" } })
		tabs:Select("a")
		eq(Assets().IconText("no_such_icon", 14, true), "")
	end)

	it("leaves the word alone when a role's icon is missing", function()
		local names, kept = Assets().iconNames, Assets().iconNames.role_tank
		names.role_tank = "no_such_glyph"
		local ok, err = pcall(function()
			eq(Assets().RoleText("tank"), "")
			eq(Assets().RoleLabel("tank", "Tank"), "Tank")
		end)
		names.role_tank = kept
		truthy(ok, err)
	end)
end)
