-- RosterModel (M2.3; SPEC-05 §1 ROS-01, ROS-02): columns, search, filters, sorting and the grouped-by-account rows are
-- plain functions of the roster and the account groups, tested here without a frame.
local seeded
local seed
local function A()
	local a = AzerothAccord
	if seeded ~= a then seeded = a seed(a) end   -- the records need the addon, which is not loaded yet in before_boot
	return a
end
local function M() return A().RosterModel end

local ANN, BOB, BOBALT, CID, DEE = "Player-1-00000A01", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000C1D", "Player-1-00000D0E"
local OUT = "Player-1-0000CC01"

local function mockGuild()
	Mock.club.fill.professions = true
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Ann", level = 60, class = "PRIEST", rank = 1, guid = ANN, zone = "Ironforge",
			professions = { { id = 171, name = "Alchemy", rank = 300 }, { id = 182, name = "Herbalism", rank = 200 } } },
		{ name = "Bob", level = 50, class = "MAGE", rank = 3, guid = BOB, online = false, lastOnline = { 0, 0, 3, 0 }, zone = "Stormwind",
			professions = { { id = 164, name = "Blacksmithing", rank = 75 } } },
		{ name = "Bobalt", level = 30, class = "WARRIOR", rank = 4, guid = BOBALT, online = false, lastOnline = { 0, 1, 0, 0 } },
		{ name = "Cid", level = 20, class = "ROGUE", rank = 3, guid = CID, zone = "Orgrimmar" },
		{ name = "Dee", level = 60, class = "MAGE", rank = 3, guid = DEE, online = false, lastOnline = { 0, 0, 0, 5 },
			professions = { { id = 171, name = "Alchemy", rank = 150 } } },
	} }
end
seed = function(a)
	local S = a.Store
	local function acct(guid, list)
		local chars = {}
		for i, c in ipairs(list) do chars[i] = c end
		S:Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "T", chars = chars }
	end
	acct(BOB, { { guid = BOB, name = "Bob", level = 50 }, { guid = BOBALT, name = "Bobalt", level = 30 }, { guid = OUT, name = "Elsewhere", level = 12, classID = 3 } })
	acct(BOBALT, { { guid = BOBALT, name = "Bobalt", level = 30 }, { guid = BOB, name = "Bob", level = 50 } })
	a.Roster:MarkDirty()
	a.Accounts:MarkDirty()
end

local function names(model)
	local out = {}
	for _, r in ipairs(model:Rows()) do out[#out + 1] = (r.kind == "alt" and "  " or "") .. (r.entry.short or r.entry.name) end
	return out
end

local function sorted(key, desc)
	local m = M().new()
	m:SetSort(key, desc or false)
	return names(m)
end

describe("columns", function()
	before_boot(function() mockGuild() end)

	it("shows the default columns: no Likes, BattleTag, Contacts or Social (owner, 2026-11-30)", function()
		local m = M().new()
		local ids = {}
		for _, c in ipairs(m:VisibleColumns()) do ids[#ids + 1] = c.id end
		deepEq(ids, { "name", "level", "class", "rank", "zone", "lastOnline", "prof1", "prof2", "addon" })   -- no item level column (#411)
		for _, id in ipairs({ "likes", "battleTag", "contacts", "social", "nope" }) do isNil(M().COLUMN[id], id) end
	end)

	it("the widths fill the table of a default window, the room of the names and the professions", function()
		local total = 0
		-- the item level column (M19.6) takes its room from the names when it is shown
		for _, c in ipairs(M().COLUMNS) do if not c.fromName then total = total + c.width end end
		-- the table is the window less the rail and the two paddings; the cells start and end 8 inside it
		local room = A().Window.WIDTH - 80 - 2 * A().Shell.PAD - 16   -- (80: the width of the rail that the columns were measured for)
		truthy(total <= room and total > room - 20, total .. " of " .. room)
		truthy(M().COLUMN.name.width >= 250 and M().COLUMN.prof1.width >= 210 and M().COLUMN.prof2.width >= 210)
	end)

	it("the name column cannot be hidden; the others toggle; the order stays the table's", function()
		local m = M().new()
		falsy(m:ToggleColumn("name"))
		falsy(m:ToggleColumn("zone"))
		falsy(m:HasColumn("zone"))
		truthy(m:ToggleColumn("zone"))
		local ids = {}
		for _, c in ipairs(m:VisibleColumns()) do ids[#ids + 1] = c.id end
		eq(ids[5], "zone")
		m:SetColumns({ "level" })
		deepEq(m.columns, { "name", "level" })
		m:SetColumns({ "social", "bogus", "class" })
		deepEq(m.columns, { "name", "class" })
	end)

	it("saves the columns, the sort and the grouping per character and loads them back", function()
		local m = M().new()
		m:ToggleColumn("zone"); m:SetSort("level", true); m:SetGrouped(true)
		m:Save()
		eq(A().Config:Get("char.ui.byAccount"), true)
		local again = M().new()
		again:Load()
		falsy(again:HasColumn("zone"))
		eq(again.sort.key, "level"); eq(again.sort.desc, true); eq(again.grouped, true)
	end)

	it("a saved choice or sort of a column that left is dropped; the sort goes back to the default", function()
		A().Config:Set("char.ui.columns", { "name", "level", "ilvl", "zone", "contacts", "likes", "battleTag", "addon" })
		for _, key in ipairs({ "likes", "battleTag" }) do
			A().Config:Set("char.ui.sort", { key = key, desc = true })
			local m = M().new()
			m:Load()
			deepEq(m.columns, { "name", "level", "zone", "addon" })   -- the item level column left too (#411)
			eq(m.sort.key, "name"); eq(m.sort.desc, false)
			falsy(m:SetSort(key))
		end
	end)

	-- the five states of the Addon dot (owner, 2026-12-16), with a context of its own: 0.29.0 is the newest release
	local function ctx()
		return { latest = M().VersionNumber("0.29.0"), latestText = "0.29.0", running = { on = true } }
	end
	local function member(version, running, extra)
		local e = { hasAddon = true, addonVersion = version, guid = running and "on" or "off", online = running or false }
		for k, v in pairs(extra or {}) do e[k] = v end
		return e
	end

	it("puts the icon of the input in place of the dot, only for one whose Accord runs now", function()
		local c = ctx()
		c.inputOf = function(e) return e.guid == "on" and e.input or nil end
		local function input(e) return M().AddonInput(e, c, M().AddonState(e, c)) end
		eq(input(member("v0.29.0", true, { input = 1 })), 1)
		eq(input(member("v0.28.0", true, { input = 2 })), 2, "behind but running")
		isNil(input(member("v0.29.0", false, { input = 1, guid = "on", online = false })), "not running")
		isNil(input(member("v0.29.0", true)), "nothing heard: the dot stays")
		isNil(input(member("v0.29.0", true, { input = 7 })), "a value this release does not know")
		ne(M().AddonDot("live", 1), M().AddonDot("live"))
		ne(M().AddonDot("live", 1), M().AddonDot("live", 2))
		local e = member("v0.29.0", true, { input = 1 })
		truthy(table.concat(M().AddonTip(e, c), "\n"):find("controller", 1, true))
	end)

	it("gives each member one of five states: the version and whether it runs now", function()
		local S = M().AddonState
		eq(S(member("v0.29.0", true), ctx()), "live")
		eq(S(member("v0.30.0+dev", false), ctx()), "idle", "a higher version is up to date")
		eq(S(member("v0.28.0", true), ctx()), "liveOld")
		eq(S(member("v0.28.0", false), ctx()), "old")
		eq(S({ hasAddon = false, guid = "off" }, ctx()), "none")
		eq(S(member("@project-version@", true), ctx()), "live", "a development build is up to date")
		eq(S(member(nil, true), ctx()), "liveOld", "no version at all is from an old build")
		eq(S(member("v0.29.0", false, { guid = "on", online = false }), ctx()), "idle", "offline in the roster is not running")
		eq(S(member("v0.29.0", false, { online = true }), ctx()), "idle", "online in the game is not enough")
		eq(S(member("v0.29.0", false, { isSelf = true }), ctx()), "live", "this client's own character")
		eq(S({ hasAddon = false, guid = "on", online = true }, ctx()), "liveOld", "heard before its record arrived")
		isNil(S({ notInGuild = true, guid = "off" }, ctx()), "outside the guild: nothing to say")
		eq(S(member("v0.29.0", false, { notInGuild = true }), ctx()), "idle")
	end)

	it("draws a dot, not the version; the tooltip says the state, the version and what is not known", function()
		local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
		local text = M().Cell("addon", member("v0.29.0", true), nil, ctx())
		truthy(text:find("^|T") and not text:find("0.29", 1, true), text)
		local seen = {}
		for _, e in ipairs({ member("v0.29.0", true), member("v0.29.0", false), member("v0.28.0", true), member("v0.28.0", false),
			{ hasAddon = false, guid = "off" } }) do
			local dot = M().Cell("addon", e, nil, ctx())
			falsy(seen[dot], "every state looks different")
			seen[dot] = true
		end
		eq((M().Cell("addon", { notInGuild = true }, nil, ctx())), "")
		deepEq(M().AddonTip(member("v0.29.0", true), ctx()), { L["ADDON_STATE_LIVE"], L["ADDON_TIP_VERSION"]:format("0.29.0") })
		deepEq(M().AddonTip(member("v0.28.0", false, { online = true }), ctx()), { L["ADDON_STATE_OLD"],
			L["ADDON_TIP_VERSION"]:format("0.28.0"), L["ADDON_TIP_LATEST"]:format("0.29.0"), L["ADDON_TIP_UNHEARD"] })
		deepEq(M().AddonTip(member("@project-version@", false), ctx()), { L["ADDON_STATE_IDLE"], L["ADDON_TIP_DEV"] })
		deepEq(M().AddonTip({ hasAddon = false, guid = "off" }, ctx()), { L["ADDON_STATE_NONE"] })
		eq(M().AddonTip(member("|cffff0000v1\n", false), ctx())[2], L["ADDON_TIP_VERSION"]:format("||cffff0000v1"), "text of others is cleaned")
		eq(M().VersionNumber("v0.16.0"), 16000); eq(M().VersionNumber("0.9.2"), 9002); isNil(M().VersionNumber("@project-version@"))
	end)

	it("adds the shape of the state in a colour-vision mode, and nothing in the normal one", function()
		local plain = M().AddonDot("live")
		truthy(A().Theme.ApplyVision("rg"))
		local cued = M().AddonDot("live")
		truthy(#cued > #plain and cued:find(" |T", 1, true), cued)
		falsy(M().AddonDot("none"):find(" |T", 1, true), "white means no state colour")
		A().Theme.ApplyVision("normal")
		eq(M().AddonDot("live"), plain)
	end)

	it("draws up to date and not running as the red power symbol, apart from the old red by shape and cue (#882)", function()
		local S = M().ADDON_STATES
		eq(S.idle.tone, "err"); eq(S.idle.tone, S.old.tone, "the same red, no new one")
		eq(S.idle.glyph, "power_settings_new"); eq(S.old.glyph, "fiber_manual_record")
		truthy(A().Assets.IconCoords("power_settings_new"), "the glyph is in the atlas")
		ne(M().AddonDot("idle"), M().AddonDot("old"))
		falsy(M().AddonDot("idle"):find(" |T", 1, true), "no cue in the normal mode")
		isNil(M().AddonInput(member("v0.29.0", false, { input = 1 }), ctx(), "idle"), "never the controller or the mouse")
		truthy(A().Theme.ApplyVision("rg"))
		local idle, old = M().AddonDot("idle"), M().AddonDot("old")
		truthy(idle:find(" |T", 1, true) and old:find(" |T", 1, true), "both have a cue")
		ne(idle:match(" (|T.*)$"), old:match(" (|T.*)$"), "the cue is not the cross")
		A().Theme.ApplyVision("normal")
	end)

	it("sorts the Addon column by state, then by version; never seen with Accord always last", function()
		local recs = A().Store:Records("accounts")
		recs[BOB].addonVersion, recs[BOBALT].addonVersion = "v0.16.0", "v0.9.2"
		recs[ANN] = { id = ANN, author = ANN, rev = 1, time = GetServerTime(), token = "A", chars = { { guid = ANN, name = "Ann" } },
			addonVersion = "@project-version@" }
		A().Roster:MarkDirty()
		-- Testchar (running) and Ann (a development build) are up to date; Bobalt and Bob are offline and behind
		A().Updates.Latest = function() return "0.29.0" end
		local up = sorted("addon")
		eq(up[1], "Testchar"); eq(up[2], "Ann")
		deepEq(up, { "Testchar", "Ann", "Bobalt", "Bob", "Cid", "Dee" })
		deepEq(sorted("addon", true), { "Bob", "Bobalt", "Ann", "Testchar", "Cid", "Dee" })
	end)

	it("ignores damaged saved choices", function()
		A().Config.db.char.ui.columns = { 1, "x" }
		A().Config.db.char.ui.sort = { key = "bogus" }
		local m = M().new()
		m:Load()
		eq(m.sort.key, "name")
		truthy(m:HasColumn("name"))
	end)
end)

describe("ROS-01: sorting", function()
	before_boot(function() mockGuild() end)

	it("by name, both ways, and a second click on the same column reverses", function()
		deepEq(sorted("name"), { "Ann", "Bob", "Bobalt", "Cid", "Dee", "Testchar" })
		local m = M().new()
		m:SetSort("name")
		truthy(m.sort.desc)
		m:SetSort("name")
		falsy(m.sort.desc)
		deepEq(sorted("name", true), { "Testchar", "Dee", "Cid", "Bobalt", "Bob", "Ann" })
	end)

	it("by level with the name as the tie-break", function()
		deepEq(sorted("level", true), { "Ann", "Dee", "Testchar", "Bob", "Bobalt", "Cid" })
		deepEq(sorted("level", false), { "Cid", "Bobalt", "Bob", "Ann", "Dee", "Testchar" })
	end)

	it("by rank, the Guild Master end first", function()
		local list = sorted("rank")
		eq(list[1], "Ann")
	end)

	it("by class name and by zone", function()
		local list = sorted("class")
		eq(list[1], "Bob")   -- Mage first, Warrior (Bobalt, Testchar) last
		eq(list[#list], "Testchar")
		eq(sorted("zone")[1], "Ann")
	end)

	it("by last online: online first, then the most recent; a missing value last whatever the direction", function()
		local list = sorted("lastOnline")
		deepEq({ list[#list - 2], list[#list - 1], list[#list] }, { "Dee", "Bob", "Bobalt" })
		local desc = sorted("lastOnline", true)
		eq(desc[1], "Bobalt")
	end)

	it("by profession: members without one are last in both directions", function()
		local up, down = sorted("prof1", false), sorted("prof1", true)
		deepEq({ up[1], up[2], up[3] }, { "Ann", "Dee", "Bob" })
		deepEq({ down[1], down[2], down[3] }, { "Bob", "Ann", "Dee" })
		for _, list in ipairs({ up, down }) do
			local tail = {}
			for i = 4, #list do tail[list[i]] = true end
			truthy(tail.Cid and tail.Bobalt and tail.Testchar)
		end
	end)

	it("refuses an unknown column", function()
		falsy(M().new():SetSort("bogus"))
	end)
end)

describe("ROS-01: search and filters", function()
	before_boot(function() mockGuild() end)

	it("searches names without case or position, and professions", function()
		local m = M().new()
		m:SetSearch("BOB")
		deepEq(names(m), { "Bob", "Bobalt" })
		m:SetSearch("alch")
		deepEq(names(m), { "Ann", "Dee" })
		m:SetSearch("zzz")
		eq(m:Count(), 0)
		m:SetSearch("")
		eq(m:Count(), 6)
		falsy(m:SetSearch(""))
	end)

	it("filters by online", function()
		local m = M().new()
		m:SetFilter("online", true)
		deepEq(names(m), { "Ann", "Cid", "Testchar" })
	end)

	it("filters by class and by rank", function()
		local m = M().new()
		m:SetFilter("class", "MAGE")
		deepEq(names(m), { "Bob", "Dee" })
		m:SetFilter("class", nil)
		m:SetFilter("rank", 3)
		deepEq(names(m), { "Bob", "Cid", "Dee", "Testchar" })
		m:SetFilter("rank", 0)
		eq(m:Count(), 0)
	end)

	it("filters by profession id or by lower-case name", function()
		local m = M().new()
		m:SetFilter("profession", 171)
		deepEq(names(m), { "Ann", "Dee" })
		m:SetFilter("profession", "blacksmithing")
		deepEq(names(m), { "Bob" })
	end)

	it("combines the filters with the search", function()
		local m = M().new()
		m:SetFilter("online", true); m:SetFilter("class", "PRIEST"); m:SetSearch("an")
		deepEq(names(m), { "Ann" })
		truthy(m:HasFilters())
		m:ClearFilters()
		falsy(m:HasFilters())
		eq(m:Count(), 6)
	end)

	it("offers the classes, ranks and professions the guild has", function()
		local m = M().new()
		local keys = {}
		for _, c in ipairs(m:Choices("class")) do keys[#keys + 1] = c.key end
		deepEq(keys, { "MAGE", "PRIEST", "ROGUE", "WARRIOR" })
		local ranks = {}
		for _, c in ipairs(m:Choices("rank")) do ranks[#ranks + 1] = c.key end
		deepEq(ranks, { 1, 3, 4 })
		local profs = {}
		for _, c in ipairs(m:Choices("profession")) do profs[#profs + 1] = c.label end
		deepEq(profs, { "Alchemy", "Blacksmithing", "Herbalism" })
	end)

	it("rebuilds the rows only after a change", function()
		local m = M().new()
		local first = m:Rows()
		eq(m:Rows(), first)
		m:SetFilter("online", true)
		ne(m:Rows(), first)
	end)
end)

describe("ROS-02: grouped by account", function()
	before_boot(function() mockGuild() end)

	local function grouped()
		local m = M().new()
		m:SetGrouped(true)
		return m
	end

	it("shows one row per account, collapsed, with the number of alts", function()
		local m = grouped()
		deepEq(names(m), { "Ann", "Bob", "Cid", "Dee", "Testchar" })
		local bob = m:Rows()[2]
		eq(bob.kind, "group"); eq(bob.count, 2); falsy(bob.expanded)
		eq(m:Rows()[1].kind, "member")
	end)

	it("expands to the alts under the main, including a character outside the guild", function()
		local m = grouped()
		local id = A().Accounts:GroupOf(BOB).id
		truthy(m:ToggleExpand(id))
		deepEq(names(m), { "Ann", "Bob", "  Bobalt", "  Elsewhere", "Cid", "Dee", "Testchar" })
		local alt = m:Rows()[3]
		eq(alt.kind, "alt"); eq(alt.depth, 1)
		local out = m:Rows()[4].entry
		truthy(out.notInGuild); eq(out.classFile, "HUNTER"); eq(out.level, 12)
		falsy(m:ToggleExpand(id))
		eq(m:Count(), 5)
	end)

	it("the row of an alt outside the guild says only when it last logged in (2026-11-28)", function()
		local m = grouped()
		m:ToggleExpand(A().Accounts:GroupOf(BOB).id)
		local day = GetServerTime() - GetServerTime() % 86400
		local rec = A().Store:Records("accounts")[BOB]
		rec.chars[3].guild, rec.chars[3].seen = "Other Guild", day - 2 * 86400
		A().Accounts:MarkDirty()
		m:Invalidate()
		local out = m:Rows()[4].entry
		eq(M().Cell("lastOnline", out), "2 d ago")
		rec.chars[3].guild = ""
		A().Accounts:MarkDirty()
		m:Invalidate()
		eq(M().Cell("lastOnline", m:Rows()[4].entry), "2 d ago")
		rec.chars[3].guild, rec.chars[3].seen = nil, nil
		A().Accounts:MarkDirty()
		m:Invalidate()
		eq(M().Cell("lastOnline", m:Rows()[4].entry), "unknown")
	end)

	it("orders the accounts by their main's value, and the alts like any list", function()
		local m = grouped()
		m:ExpandAll(true)
		m:SetSort("level", true)
		deepEq(names(m), { "Ann", "Dee", "Testchar", "Bob", "  Bobalt", "  Elsewhere", "Cid" })
	end)

	it("sorts by last online with the most recent member of the account", function()
		local m = grouped()
		m:SetSort("lastOnline", false)
		local list = names(m)
		eq(list[#list], "Bob")   -- Bob was seen 3 days ago, Dee 5 hours ago
		eq(list[#list - 1], "Dee")
	end)

	it("keeps an account when only an alt matches the filters, opened on the alt (review UI-08)", function()
		local m = grouped()
		m:SetFilter("class", "WARRIOR")   -- Bobalt and Testchar
		deepEq(names(m), { "Bob", "  Bobalt", "Testchar" })
		local id = A().Accounts:GroupOf(BOB).id
		falsy(m:ToggleExpand(id), "the first click closes what the filter opened")
		deepEq(names(m), { "Bob", "Testchar" })
		truthy(m:ToggleExpand(id))
		deepEq(names(m), { "Bob", "  Bobalt", "Testchar" })
		m:SetFilter("class", nil)
		m:ExpandAll(false)
		deepEq(names(m), { "Ann", "Bob", "Cid", "Dee", "Testchar" }, "without filters the accounts are closed again")
	end)

	it("searches inside the accounts and shows the alt found (review UI-08)", function()
		local m = grouped()
		m:SetSearch("bobalt")
		deepEq(names(m), { "Bob", "  Bobalt" })
		m:SetSearch("bob")
		deepEq(names(m), { "Bob", "  Bobalt" }, "the main matches too: the alt it found is shown under it")
	end)

	it("finds a Cyrillic or accented name typed in lower case (review L10N-04)", function()
		local m = M().new()
		m:SetGrouped(false)
		local e = m:Members()[1]
		e.name, e.short = "Жора-Гордунни", "Жора"
		m:Invalidate()
		m:SetSearch("жора")
		eq(m:Count(), 1)
		eq(m:Rows()[1].entry, e)
		e.name, e.short = "Éloïse", "Éloïse"
		m:Invalidate()
		m:SetSearch("éloï")
		eq(m:Count(), 1)
	end)

	it("counts the characters that match, not the rows (review UI-09)", function()
		local m = grouped()
		eq(m:MatchCount(), #m:Members())
		m:SetFilter("class", "WARRIOR")
		eq(m:MatchCount(), 2)
		eq(m:Count(), 3)
	end)

	it("works out a sort key once per member (review UI-07)", function()
		local m = M().new()
		local calls, list = 0, {}
		for i = 1, 40 do list[i] = { name = ("M%02d"):format(41 - i), guid = "g" .. i } end
		local key = M().Memo(function(e) calls = calls + 1 return e.name end)
		table.sort(list, function(a, b) return key(a) < key(b) end)
		eq(calls, 40)
		eq(list[1].name, "M01")
		-- and the model sorts through it: a column's key is asked once per member
		local asked = 0
		local orig = A().Roster.ClassName
		A().Roster.ClassName = function(f) asked = asked + 1 return orig(f) end
		m:SetSort("class", false)
		m:Rows()
		A().Roster.ClassName = orig
		truthy(asked > 0 and asked <= #m:Members(), "the class asked once per member, not per comparison: " .. asked)
	end)

	local function member(m, name)
		for _, e in ipairs(m:Members()) do if e.name == name then return e end end
	end

	it("a group row shows the character that is online, even an alt, else the main (#881)", function()
		local m = grouped()
		eq(m:Rows()[2].entry.name, "Bob")   -- everyone of the account offline: the main
		member(m, "Bobalt").online = true
		m:Invalidate()
		local row = m:Rows()[2]
		eq(row.kind, "group"); eq(row.entry.name, "Bobalt"); eq(row.main.name, "Bob")
		eq(row.count, 2, "the same number of other characters")
		eq(row.id, "g:" .. A().Accounts:GroupOf(BOB).id, "the row is the account's, not the shown character's")
		member(m, "Bobalt").online = false
		m:Invalidate()
		eq(m:Rows()[2].entry.name, "Bob")
	end)

	it("the expanded list holds the other characters, the main included, and the state stays with the account (#881)", function()
		local m = grouped()
		local id = A().Accounts:GroupOf(BOB).id
		m:ToggleExpand(id)
		member(m, "Bobalt").online = true
		m:Invalidate()
		deepEq(names(m), { "Ann", "Bobalt", "  Bob", "  Elsewhere", "Cid", "Dee", "Testchar" })
		truthy(m:Rows()[2].expanded, "another character logging in does not close it")
		member(m, "Bobalt").online = false; member(m, "Bob").online = true
		m:Invalidate()
		deepEq(names(m), { "Ann", "Bob", "  Bobalt", "  Elsewhere", "Cid", "Dee", "Testchar" })
	end)

	it("sorts and filters a group row by the shown character (#881)", function()
		local m = grouped()
		member(m, "Bobalt").online = true   -- level 30, a warrior; Bob is level 50
		m:Invalidate()
		m:SetSort("level", false)
		deepEq(names(m), { "Cid", "Bobalt", "Ann", "Dee", "Testchar" })
		m:SetFilter("class", "MAGE")   -- the online warrior does not pass: the account is listed by its main
		deepEq(names(m), { "Bob", "Dee" })
	end)

	it("two characters online at once do not crash: the most recently seen is shown (#881)", function()
		local m = grouped()
		member(m, "Bob").online = true; member(m, "Bob").lastOnlineHours = 5
		member(m, "Bobalt").online = true; member(m, "Bobalt").lastOnlineHours = 1
		m:Invalidate()
		eq(m:Rows()[2].entry.name, "Bobalt")
	end)

	it("without accounts every member is a row of its own", function()
		A().Store:Records("accounts")[BOB] = nil
		A().Store:Records("accounts")[BOBALT] = nil
		A().Accounts:MarkDirty()
		eq(grouped():Count(), 6)
	end)
end)

describe("cell texts", function()
	before_boot(function() mockGuild() end)

	it("writes the last online time in the largest unit", function()
		local T = M().LastOnlineText
		eq(T(0), "< 1 h ago"); eq(T(5), "5 h ago"); eq(T(48), "2 d ago"); eq(T(24 * 59), "59 d ago")
		eq(T(24 * 90), "3 mo ago"); eq(T(24 * 800), "2 y ago"); eq(T(nil), "unknown")
	end)

	it("writes professions with their rank, and the cells of a member", function()
		eq(M().ProfessionText({ name = "Alchemy", rank = 300 }), "Alchemy 300")
		eq(M().ProfessionText({ name = "Alchemy" }), "Alchemy")
		eq(M().ProfessionText({ id = 171 }), "Skill 171")
		local ann = A().Roster:ByGUID(ANN)
		deepEq({ M().Cell("name", ann) }, { "Ann", "class" })
		deepEq({ M().Cell("class", ann) }, { "Priest", "class" })
		deepEq({ M().Cell("lastOnline", ann) }, { "Online", "green" })
		eq((M().Cell("prof1", ann)), "Alchemy 300")
		eq((M().Cell("prof2", ann)), "Herbalism 200")
		eq((M().Cell("prof2", A().Roster:ByGUID(BOB))), "")
		eq((M().Cell("lastOnline", A().Roster:ByGUID(BOB))), "3 d ago")
		eq((M().Cell("level", ann)), "60")
	end)

	it("marks shared professions as muted", function()
		local e = { professions = { { name = "Mining", rank = 10, source = "shared" } }, hasAddon = true, addonVersion = "0.2.0" }
		deepEq({ M().Cell("prof1", e) }, { "Mining 10", "muted" })
	end)
end)

describe("a guild of 1000 members", function()
	it("sorts, filters and groups within the budget", function()
		local list = {}
		for i = 1, 999 do
			list[i] = { name = "M" .. i, level = 1 + i % 60, class = (i % 2 == 0) and "MAGE" or "WARRIOR", rank = 2 + i % 3,
				online = i % 5 == 0, guid = ("Player-1-%08X"):format(0x5000 + i), lastOnline = { 0, 0, i % 20, 0 } }
		end
		Mock.guild.Set{ name = "Big", myRank = 3, members = list }
		A().Roster:Build()
		local m = M().new()
		local started = Mock.RealClock()
		m:SetSort("level", true); eq(m:Count(), 1000)
		m:SetSort("lastOnline"); m:SetFilter("online", true); m:SetFilter("class", "MAGE")
		truthy(m:Count() > 0)
		m:ClearFilters(); m:SetGrouped(true); eq(m:Count(), 1000)
		m:SetSearch("m99")
		truthy(m:Count() > 0)
		truthy(Mock.RealClock() - started < 2, "took " .. (Mock.RealClock() - started) .. " s")
	end)
end)

describe("Role filter and Main spec (#492)", function()
	before_boot(function(M) M.features = { season = true } mockGuild() end)

	local function declare()
		local t = GetServerTime()
		local S = A().Store
		S:Records("season")["S:1"] = { id = "S:1", kind = "season", n = 1, name = "Naxx", start = 20261201, opened = t,
			author = ANN, rev = 1, time = t }
		S:Records("season")["E:1:" .. BOB] = { id = "E:1:" .. BOB, kind = "entry", n = 1, class = "MAGE", first = t,
			unsure = false, ms1 = { spec = "FROST", role = "ranged" }, author = BOB, rev = 1, time = t }
	end

	it("keeps only the members of the role; those without one only under all", function()
		-- the role comes from the talents, as the member's own client says it in `ri` (M40.1, ADR 0063), not from the declaration
		declare()
		A().Store:Records("accounts")[BOB] = { id = BOB, author = BOB, rev = 1, time = 1, token = "TBOB", chars = { { guid = BOB } }, ri = "r" }
		A().Accounts:MarkDirty()
		local m = M().new()
		eq(m:Count(), 6)
		m:SetFilter("role", "damage")
		deepEq(names(m), { "Bob" })
		eq(m:MatchCount(), 1)
		m:SetFilter("role", "healer")
		eq(m:Count(), 0)
		m:SetFilter("role", nil)
		eq(m:Count(), 6)
	end)

	it("shows MS1 only with an open season, sorts by it and keeps the names wide enough", function()
		local m = M().new()
		m:ToggleColumn("ms1")
		falsy(M().ColumnOn(M().COLUMN.ms1))
		for _, c in ipairs(m:VisibleColumns()) do truthy(c.id ~= "ms1") end
		declare()
		m:Invalidate()
		truthy(M().ColumnOn(M().COLUMN.ms1))
		eq(m:VisibleColumns()[4].id, "ms1")
		truthy(m:VisibleColumns()[1].width >= M().NAME_MIN)
		local bob = A().Roster:ByGUID(BOB)
		eq((M().Cell("ms1", bob)), "Frost")
		eq((M().Cell("ms1", A().Roster:ByGUID(CID))), "")
		m:SetSort("ms1", false)
		eq(names(m)[1], "Bob")
	end)
end)
