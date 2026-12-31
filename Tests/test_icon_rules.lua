-- The rule of the icons (docs/specs/ui-icons.md, owner, 2026-12-01): one name, one icon. The document lists every icon
-- of the atlas with what it means and every place of the code that picks it; this test reads the document and the
-- addon's tables of icons and fails when they differ, or when one name (a key, or the English label of a button) is
-- drawn with two icons that the document does not list as a wanted exception.
local function A() return AzerothAccord end

-- Every place of the code that picks an icon by a name: "where.key" -> the glyph of the atlas.
local function collect()
	local a = A()
	local Assets = a.Assets
	local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
	local refs, names = {}, {}
	local function glyph(icon) return Assets.iconNames[icon] or icon end
	local function add(where, key, icon, name)
		local ref = where .. "." .. tostring(key)
		refs[ref] = glyph(icon)
		-- the name that must keep its icon everywhere: a page "officers:trials" is "trials"
		names[ref] = (name or tostring(key):match("([^:]+)$")):lower()
	end
	local function each(where, tbl)
		for key, icon in pairs(tbl or {}) do add(where, key, icon) end
	end
	for _, d in ipairs(a.Shell.DESTINATIONS) do add("nav", d.id, d.icon) end
	each("page", a.Shell.PAGE_ICONS)
	each("notice", a.Toast.ICONS)
	add("notice", "other", a.Toast.FALLBACK_ICON)
	each("card", a.MemberCard.SECTION_ICONS)
	each("home", a.ActionsView.MODULE_ICONS)
	for level, icon in pairs(a.ActionsView.URGENCY_ICON) do add("urgency", level, icon, level == 2 and "warn" or "err") end
	each("tone", a.Widgets.TONE_ICONS)
	each("cue", a.Theme.CUE_ICONS)
	each("community", a.CommunitySettings.ICONS)
	each("groupkind", a.GroupsModel.KIND_ICON)
	each("groupstyle", a.GroupsModel.STYLE_ICON)
	add("group", "fits", a.GroupsModel.FITS_ICON)
	each("legacy", a.LegacyView.ICONS)
	each("profile", a.ProfileEditorModel.ICONS)
	each("recruit", a.ProfileEditorModel.STATUS_ICONS)
	each("activity", a.GuildPageModel.ACTIVITY_ICONS)
	each("progress", a.ProgressView.MODE_ICON)
	each("partners", a.PartnersView.MODE_ICON)
	each("overtime", a.OverTimeView.MODE_ICON)
	each("diary", a.DiaryView.KIND_ICON)
	each("todo", a.TodoView.MODE_ICON)
	each("reminder", a.TodoView.KIND_ICON)
	each("timeline", a.OfficersView.TIMELINE_ICONS)
	each("buildctx", a.BuildsShell.CONTEXT_ICONS)
	each("quests", a.QuestsView.ICONS)
	each("find", a.DiscoveredView.ICONS)   -- Find a guild (M24.5)
	-- the filters of the Quests page (issue #383), by their English label
	for id, icon in pairs(a.QuestsView.CHIP_ICONS) do add("questchip", id, icon, L[a.QuestsView.CHIPS[id]]) end
	each("rares", a.RaresView.ICONS)
	each("blacklist", a.BlacklistView.ICONS)   -- the column Shared of the private blacklist (M33.2)
	-- the guild events (M32.4), by their English word
	for id, icon in pairs(a.ScheduleView.ICONS) do add("event", id, icon, L["EVT_" .. id:upper()]) end
	-- the attendance of the guild events (M32.8), by its English word
	for _, s in ipairs(a.AttendanceModel.STATES) do add("attendance", s.icon, a.AttendanceModel.ICONS[s.icon], L[s.word]) end
	each("role", Assets.roleIcons)
	each("talentrole", Assets.talentIcons)   -- the role by the talents: the Roster and the member card (M40.1)
	each("state", a.RecordState.ICONS)   -- the new sync engine (M30.4)
	for id, m in pairs(a.BankView.modes) do add("bankmode", id, m.icon) end
	for id, m in pairs(a.ReputationView.modes) do add("repmode", id, m.icon) end
	for id, m in pairs(a.MarketView.modes) do add("marketmode", id, m.icon) end
	-- a button's name is its English label: two buttons that say the same word show the same icon
	for _, entry in ipairs(Assets.ACTIONS) do
		for key in entry[2]:gmatch("[A-Z0-9_]+") do add("action", key, entry[1], L[key]) end
	end
	return refs, names
end

-- The document: its table of icons (glyph -> the places listed) and its wanted exceptions (name -> true).
local function readDoc()
	local text = assert(Mock.ReadDoc("specs/ui-icons.md"), "docs/specs/ui-icons.md")
	local rows, rowCount, exceptions, section = {}, {}, {}, nil
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("\r$", "")
		local heading = line:match("^##%s+(.-)%s*$")
		if heading then section = heading:match("^(%d+)") end
		if section == "3" then
			local glyph, rest = line:match("^|%s*`([%w_]+)`%s*|(.*)$")
			if glyph then
				rowCount[glyph] = (rowCount[glyph] or 0) + 1
				rows[glyph] = rows[glyph] or {}
				local uses = rest:match("|([^|]*)|%s*$") or ""
				for ref in uses:gmatch("`([%w_]+%.[%w_:]+)`") do rows[glyph][ref] = true end
			end
		elseif section == "4" then
			local name = line:match("^%-%s+`([^`]+)`")
			if name then exceptions[name:lower()] = true end
		end
	end
	return rows, rowCount, exceptions
end

local function atlas()
	local out = {}
	for _, g in ipairs(A().Assets.glyphs) do out[g] = true end
	for _, g in ipairs(A().Assets.filledGlyphs) do out[g] = true end
	return out
end

describe("the rule of the icons (docs/specs/ui-icons.md)", function()
	it("lists every icon of the atlas once, and nothing else", function()
		local rows, rowCount = readDoc()
		local glyphs = atlas()
		for g in pairs(glyphs) do eq(rowCount[g], 1, "the document has one row for " .. g) end
		for g in pairs(rows) do truthy(glyphs[g], g .. " is in the document but not in the atlas") end
	end)

	it("lists every place of the code under the icon it shows, and no place that is gone", function()
		local refs = collect()
		local rows = readDoc()
		local listed = {}
		for g, uses in pairs(rows) do
			for ref in pairs(uses) do
				eq(refs[ref], g, ref .. " is listed under " .. g)
				listed[ref] = true
			end
		end
		for ref, g in pairs(refs) do truthy(listed[ref], ref .. " (" .. g .. ") is missing from the document") end
	end)

	it("draws one name with one icon, except the names the document lists as wanted", function()
		local refs, names = collect()
		local _, _, exceptions = readDoc()
		local byName = {}
		for ref, g in pairs(refs) do
			local n = names[ref]
			byName[n] = byName[n] or {}
			byName[n][g] = byName[n][g] or {}
			table.insert(byName[n][g], ref)
		end
		local mixed = {}
		for n, icons in pairs(byName) do
			local list = {}
			for g, where in pairs(icons) do
				table.sort(where)
				list[#list + 1] = g .. " (" .. table.concat(where, ", ") .. ")"
			end
			if #list > 1 then
				table.sort(list)
				mixed[n] = true
				truthy(exceptions[n], "\"" .. n .. "\" has " .. #list .. " icons: " .. table.concat(list, "; "))
			end
		end
		for n in pairs(exceptions) do truthy(mixed[n], "the exception \"" .. n .. "\" has one icon now: drop it") end
	end)
end)
