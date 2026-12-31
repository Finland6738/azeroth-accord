-- The names of players on a client without realms (M41.1; ADR 0064; SPEC-11 §6.6): the one reader (Compat.ShownName) with the four
-- forms, when it may answer, the keys that stay as they are, the members that a form finds, FDCP as the source of the season with
-- names "Anna-Bell-Forever", and the texts that show the whole name.
local function A() return AzerothAccord end
local function C() return AzerothAccord.Compat end
local function S() return AzerothAccord.Store end

local ME, ANNA, ANNAMAY, BRAM, ORSO = "Player-1-0000A001", "Player-1-00000A01", "Player-1-00000A02", "Player-1-00000B0B", "Player-1-00000C0C"
local FORMS = { "Anna Bell", "Anna-Bell", "Anna Bell-Forever", "Anna-Bell-Forever" }

-- The client of WoW Forever: no realm, and UnitFullName gives the surname where a realm would be. `realms`: a client with them.
local function setup(opts)
	opts = opts or {}
	return function(M)
		M.features = opts.features or { season = true, raid = true, schedule = true, recruit = true, personal = true, security = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		if not opts.realms then
			M.player.realm, M.player.name = "", "Aria Stone"   -- as the guild's roster writes it; the unit gives the two parts
			local unitName = UnitName
			function UnitName(unit)
				if unitName(unit) == "Aria Stone" then return "Aria" end
				return unitName(unit)
			end
			function UnitFullName(unit) if unit == "player" then return "Aria", "Stone" end end
		end
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, members = {
			{ name = "Anna Bell", rank = 3, guid = ANNA, level = 60, class = "MAGE", online = true },
			{ name = "Anna May", rank = 3, guid = ANNAMAY, level = 60, class = "PRIEST", online = true },
			{ name = "Bram Oak", rank = 3, guid = BRAM, level = 60, class = "WARRIOR", online = true },
			{ name = "Orso", rank = 3, guid = ORSO, level = 60, class = "DRUID", online = true },
		} }
	end
end

local function ready() Mock.Advance(6) end
local function lacks(text, part) falsy(text:find(part, 1, true), part .. " in: " .. text) end
local function guidOf(entry) return entry and entry.guid or nil end

---------------------------------------------------------------------------------------------------------------------
describe("the reader without realms", function()
	local early
	before_boot(function(M)
		setup()(M)
		early = nil
		local f = CreateFrame("Frame")
		f:RegisterEvent("PLAYER_LOGIN")
		f:SetScript("OnEvent", function() early = { C().Player.NoRealms(), C().ShownName("Anna-Bell-Forever"), C().FormKey("Anna-Bell-Forever") } end)
	end)

	it("gives the four forms as the roster writes the name", function()
		truthy(C().Player.NoRealms())
		for _, form in ipairs(FORMS) do
			eq(C().ShownName(form), "Anna Bell", form)
			eq(C().ShortName(form), "Anna Bell", form)
		end
		eq(C().ShownName("Anna Bell-SomeRealm"), "Anna Bell", "a realm that the client adds after the surname")
		eq(C().ShownName("Zoë-Ødegård-Forever"), "Zoë Ødegård")
	end)

	it("never completes a first name, and leaves alone what is no name", function()
		eq(C().ShownName("Anna"), "Anna")
		eq(C().ShownName("Anna-Forever"), "Anna")
		eq(C().ShownName(ANNA), ANNA)
		eq(C().ShownName(""), "")
		isNil(C().ShownName(nil)) isNil(C().ShortName(nil))
		eq(C().ShownName(Mock.SECRET), Mock.SECRET)
	end)

	it("answers as before until the player is in the world, because a realm may still come", function()
		notNil(early)
		eq(early[1], false)
		eq(early[2], "Anna-Bell-Forever")
		eq(early[3], "anna-bell-forever")
	end)

	it("a realm that comes later puts it off for the session", function()
		eq(C().ShownName("Anna-Bell"), "Anna Bell")
		Mock.player.realm = "TestRealm"
		eq(C().ShownName("Anna-Bell"), "Anna-Bell")
		eq(C().ShownRealm("Forever"), "Forever")
		Mock.player.realm = ""
		falsy(C().Player.NoRealms(), "a client that gave a realm has realms")
		eq(C().ShownName("Anna-Bell-Forever"), "Anna-Bell-Forever")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a client with realms", function()
	before_boot(setup({ realms = true }))

	it("keeps every name, key and realm as it was", function()
		falsy(C().Player.NoRealms())
		for _, name in ipairs({ "Anna-Bell", "Anna-Bell-Forever", "Anna", "Anna-Forever" }) do eq(C().ShownName(name), name) end
		eq(C().ShortName("Anna-Bell"), "Anna")
		eq(C().ShownRealm("Forever"), "Forever")
		eq(A().Applications.FormKey("Anna-Bell-Forever"), "anna-bell-forever")
		eq(A().Applications.FormKey("Anna-TestRealm"), "anna")
		eq(A().Export.Realm("OtherRealm"), "OtherRealm")
		eq(A().Export.Realm("TestRealm"), "")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the keys that are in signed ids", function()
	before_boot(setup())

	it("stay as they were for every form understood before, and Forever adds nothing", function()
		local App, Disc, B = A().Applications, A().Discovery, A().Blacklist
		eq(App.FormKey("Anna Bell"), "anna-bell")
		eq(App.FormKey("Anna-Bell"), "anna-bell")
		eq(App.FormKey("ANNA BELL"), "anna-bell")
		eq(App.FormKey("Anna"), "anna")
		eq(App.FormKey("Anna-Forever"), "anna-forever")
		eq(App.FormKey("Anna Bell-SomeRealm"), "anna-bell-somerealm")
		isNil(App.FormKey("")) isNil(App.FormKey(nil)) isNil(Disc.FormKey(nil))
		for _, form in ipairs(FORMS) do
			eq(App.FormKey(form), "anna-bell", form)
			eq(Disc.FormKey(form), "anna-bell", form)
			eq((B.Parse(form)), "Anna Bell", form)
			eq(B.NameKey((B.Parse(form))), "anna bell|forever", form)
		end
		eq(B.NameKey("Anna Bell"), "anna bell|forever")
		eq(B.NameKey("Anna-Bell"), "anna-bell|forever", "not a form that is kept: as before")
		for _, form in ipairs({ "Anna Bell-Forever", "Anna-Bell-Forever" }) do eq(B.NameKey(form), "anna bell|forever", form) end
		eq((B.Parse("Anna")), "Anna")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the member that a form finds", function()
	before_boot(setup())
	local function observe()
		A().Security.AUTO = false
		truthy(A().Security:Start())
		for _ = 1, 3 do A().Security:Read() Mock.Advance(25) end
		eq(A().Security:GuidOfName("Bram Oak"), BRAM, "the roster was read")
	end

	it("is the one with that surname, also with two members of one first name", function()
		ready()
		observe()
		for _, form in ipairs(FORMS) do
			eq(guidOf(A().Roster:ByName(form)), ANNA, form)
			eq(guidOf(S():Member(form)), ANNA, form)
			eq(A().Security:GuidOfName(form), ANNA, form)
			eq(guidOf((A().Reach.Resolve(form))), ANNA, form)
			eq(A().MemberCard.Resolve(form), ANNA, form)
		end
		eq(guidOf(A().Roster:ByName("Anna-May-Forever")), ANNAMAY)
		eq(guidOf(A().Roster:ByName("Orso-Forever")), ORSO, "a member without a surname")
	end)

	it("is nobody for a first name alone or another surname", function()
		ready()
		observe()
		for _, name in ipairs({ "Anna", "Anna-Forever", "Bram", "Bram-Smith", "Bram-Smith-Forever" }) do
			isNil(A().Roster:ByName(name), name)
			isNil(A().Security:GuidOfName(name), name)
		end
	end)

	it("a whisper to a player outside the guild goes to the name without Forever", function()
		ready()
		local entry, name, show = A().Reach.Resolve("Zed-Hill-Forever")
		isNil(entry) eq(name, "Zed Hill") eq(show, "Zed Hill")
		entry, name, show = A().Reach.Resolve("Zed-Hill")
		isNil(entry) eq(name, "Zed-Hill", "the spelling the game gave") eq(show, "Zed Hill")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the raid list", function()
	before_boot(setup())
	local listed
	local function raid(own)
		listed = own
		local list = GetRaidRosterInfo
		function GetRaidRosterInfo(i)
			local out = { list(i) }
			if out[1] == "Aria Stone" then out[1] = listed end
			return unpack(out, 1, 11)
		end
		Mock.group.Set{ raid = true, members = {
			{ name = "Aria-May", guid = "Player-1-00000EEE", class = "ROGUE" },
			{ name = "Anna-Bell", guid = ANNA, inGuild = true, class = "MAGE" },
			{ name = "Bram Oak-Forever", guid = BRAM, inGuild = true, class = "WARRIOR" },
			{ name = "Bram-Smith", guid = "Player-1-00000EEF", class = "HUNTER" },
		} }
	end

	it("the own row is found by the whole name, not by the first name of another player", function()
		for _, own in ipairs({ "Aria", "Aria Stone", "Aria-Stone", "Aria-Stone-Forever" }) do
			raid(own)
			local out = C().Group.RaidRoster()
			eq(out.me, 5, own)
			eq(out.rank, 2, own)
		end
	end)

	it("the attendance finds the members and counts a stranger with a member's first name as another", function()
		ready()
		raid("Aria-Stone")
		local out = A().GuildEventLog.ReadRaid()
		deepEq(out.chars, { [ME] = true, [ANNA] = true, [BRAM] = true })
		eq(out.others, 2)
	end)

	it("the raid groups of an evening find their players", function()
		ready()
		raid("Aria-Stone")
		local out = A().EventsInvite.Arrange({ { char = ANNA, name = "Anna Bell", group = 2, role = "r" }, { char = BRAM, name = "Bram Oak", group = 1, role = "t" } })
		deepEq(out.missing, {})
		eq(out.moved + out.right, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("FDCP as the source of the season", function()
	before_boot(setup())
	local data
	local function install()
		local function read(k) return function() return data[k] end end
		local calls = { IsReady = function() return true end, GetVersion = function() return "1.0.4", 1 end, GetSource = function() return "LEDGER" end,
			GetSeason = function() return { id = "S3", name = "Season 3", state = "OPEN", updated = "2026-11-20" } end,
			GetPool = read("pool"), GetNight = read("night"), GetRules = function() end, GetCreditList = function() return {} end,
			GetEvents = function() return {} end, RegisterCallback = function() return true end, UnregisterCallback = function() return true end,
			-- as FDCP does: the whole name, with a space or a hyphen; a first name alone is nobody
			GetCredits = function(name) return data.credits[(name:gsub("%-", " "))] end }
		calls.GetMember = function() end
		Mock.addons.FinlandDragonCreditPoints = { loaded = true, version = "1.0.4" }
		FinlandDragonCreditPointsAPI = setmetatable({}, { __index = function(_, k) if k == "API_VERSION" then return 1 end return calls[k] end })
		A().Integrations:Refresh()
		truthy(A().Integrations:SetSource("raid", "fdcp"))
		truthy(A().Integrations:SetSource("loot", "fdcp"))
	end
	local function fill(gap)
		local function n(first, last) return first .. gap .. last .. "-Forever" end
		data = {
			pool = {
				{ name = n("Anna", "Bell"), class = "MAGE", role = "DAMAGER", ms1 = 64, status = "ACTIVE", alts = { n("Anna", "May") } },
				{ name = n("Bram", "Oak"), class = "WARRIOR", role = "TANK", ms1 = 73, status = "ACTIVE", alts = {}, twin = n("Zed", "Hill") },
			},
			credits = { ["Aria Stone"] = { name = n("Aria", "Stone"), credits = 7, place = 1, of = 3 } },
			night = { id = "N1", date = "2026-11-24", instanceID = 409, instance = "Molten Core", size = 40, raid = { n("Anna", "Bell") }, bench = { n("Bram", "Oak") } },
		}
	end

	for _, gap in ipairs({ "-", " " }) do
		local form = "Anna" .. gap .. "Bell-Forever"
		it("finds its players by " .. form, function()
			ready() fill(gap) install()
			local pool = A().FDCP.Pool()
			eq(pool[1].name, "Anna Bell") eq(pool[1].alts[1], "Anna May") eq(pool[2].twin, "Zed Hill")
			deepEq(A().Composition.Missing((A().Composition.FromPool(pool))), { "Aria Stone", "Orso" }, "who declared is not missing")
			local roles = A().Composition.SeasonRoles()
			eq(roles[A().RaidHelper.AccountKey(ANNA)].ms1, "ranged")
			eq(roles[A().RaidHelper.AccountKey(BRAM)].ms1, "tank")
			local night = A().FDCP.Night()
			deepEq(night.raid, { "Anna Bell" }) deepEq(night.bench, { "Bram Oak" })
			eq(guidOf(A().Roster:ByName(night.raid[1])), ANNA)
			for _, p in ipairs(pool) do notNil(A().MemberCard.Resolve(p.name), p.name) end
		end)

		it("shows the names and the own credits with " .. form, function()
			ready() fill(gap) install()
			local V = A().RaidView
			local m = V.Model()
			notNil(m.mine) eq(m.mine.name, "Aria Stone") eq(m.mine.credits, 7)
			local out = {}
			for _, l in ipairs(V.Lines(m)) do out[#out + 1] = l.text end
			local text = table.concat(out, "\n")
			contains(text, "Anna Bell · ") contains(text, "Bram Oak · ") contains(text, "In the raid (1): Anna Bell\n") lacks(text, "-Forever")
			eq(A().LootPage.Model().fdcp.mine.credits, 7)
		end)
	end
end)

---------------------------------------------------------------------------------------------------------------------
describe("the texts", function()
	before_boot(setup())

	it("the recruitment message gives the name that can be whispered", function()
		ready()
		for _, format in ipairs({ "chat", "discord" }) do
			local text = A().Recruit:Build(format)
			contains(text, "Aria Stone") lacks(text, "Forever")
		end
	end)

	it("an export has the whole name and an empty realm", function()
		ready()
		eq(A().Export.Realm("Forever"), "")
		eq(C().ShownRealm("Forever"), "")
		local text = A().Export.Build("roster", "csv", A().Roster:Members())
		contains(text, "Anna Bell,,") lacks(text, "Forever")
	end)

	it("the preview of a backup names the class where a realm would stand", function()
		ready()
		local lines = table.concat(A().Backup.PreviewLines({ token = "kept", present = 0, replaced = 0, settings = {},
			added = { { name = "Anna Bell", realm = "Forever", classID = 8 } }, mains = { { realm = "Forever", old = "Bram Oak", new = "Anna Bell" } },
			guilds = { { key = "Forever/Accord", restore = 2, keep = 1 } } }), "\n")
		contains(lines, "Anna Bell") contains(lines, "Mage") contains(lines, "Bram Oak -> Anna Bell") contains(lines, "Accord")
		lacks(lines, "Forever")
	end)

	it("the own characters have no realm column", function()
		ready()
		truthy(A().Shell:OpenView("characters"))
		local V = A().MyCharactersView
		local ids = {}
		for _, c in ipairs(V.frame.table.columns) do ids[c.id] = true end
		truthy(ids.name) truthy(ids.guild) isNil(ids.realm)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("what acts gets the stored name, what is shown the read one", function()
	before_boot(setup({ features = { discovery = true, applications = true, actions = true } }))

	it("a block whose name has something after the surname is shown short, and its button lifts it", function()
		ready()
		local stored = "Zed-Hill-Far"
		truthy(A().AppInbox:Block(stored))
		local rows = A().AppDesk.BlockedRows()
		eq(#rows, 1) eq(rows[1].who, stored) eq(rows[1].name, "Zed Hill")
		truthy(A().OfficersView:OpenPage("applications"))
		local V = A().AppDeskView
		V.filter = "blocked"
		V:Redraw(A().OfficersView)
		local list = V.frame.blocked
		eq(list.columns[1].text(list:GetData()[1]), "Zed Hill")
		list.rows[1].unblock:Click()
		eq(#A().AppDesk.BlockedRows(), 0, "the stored name has the key of the block")
		isNil(A().AppInbox:IsBlocked(stored))
		local said = table.concat(Mock.PlainOutput(), "\n")
		contains(said, "Zed Hill") lacks(said, stored)
		eq(#Mock.errors, 0)
	end)
end)
