-- The guild-less home (M20.5; SPEC-25 §9, §11; DIS-06, DIS-08; SPEC-10 Q127, Q147, Q154, Q159, Q160, Q167, Q168,
-- Q173-Q180). Its done-when: a discovered guild stays listed after a reload; the panel never offers to whisper a member.
-- Also: the reduced rail without a guild and the usual rail back on joining one, the Discover page from the request to the
-- profile (requirements checked against the character, "looking for your class"), the list with its filters and Remove,
-- the members' read-only page, the switch `discovery` off.
local function A() return AzerothAccord end
local function D() return AzerothAccord.Discovery end
local function Dd() return AzerothAccord.Discovered end
local function GP() return AzerothAccord.GuildProfile end
local function DM() return AzerothAccord.DiscoverModel end
local function V() return AzerothAccord.DiscoverView end
local function LV() return AzerothAccord.DiscoveredView end
local function MV() return AzerothAccord.GuildProfileView end
local function Sh() return AzerothAccord.Shell end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = BOB },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C" },
	{ name = "Cora", class = "PRIEST", rank = 3, guid = "Player-1-00000C0D" },
	{ name = "Dain", class = "ROGUE", rank = 3, guid = "Player-1-00000C0E" },
	{ name = "Elda", class = "DRUID", rank = 3, guid = "Player-1-00000C0F" },
	{ name = "Fenn", class = "HUNTER", rank = 3, guid = "Player-1-00000C10" },
}

-- A level-10 mage without a guild, with Bob (guild "Accord", same faction) targeted.
local function outsider(features)
	return function(Mk)
		Mk.features = features or { discovery = true }
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", ME, 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
		Mk.players.Set("target", { name = "Bob", second = "Stone", guid = BOB, faction = "Horde", guild = "Accord",
			members = 42, points = 0 })
	end
end

local function member(features)
	return function(Mk)
		Mk.features = features or { discovery = true }
		Mk.player.name, Mk.player.guid = "Aria", ME
		Mk.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
	end
end

-- A message from another player, through the codec and the transport, as the wire brings it.
local function deliver(sender, fields)
	local text = assert(A().Codec:Encode("GPROF", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function profile(over)
	local p = { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [8] = 8, [5] = 2 },
		newb = true, minL = 20, disc = "accord-guild", first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(over or {}) do if v == false then p[k] = nil else p[k] = v end end
	return p
end

local function dataAnswer(over, pOver)
	local msg = { k = "data", g = "Accord", f = "Horde", p = profile(pOver), at = 1767312000 }
	for k, v in pairs(over or {}) do msg[k] = v end
	return msg
end

-- Asks Bob and lets his answer arrive.
local function discover(over, pOver)
	truthy(D():Ask({ unit = "target" }))
	deliver("Bob-Stone", dataAnswer(over, pOver))
	eq(D():Current().status, "data")
end

-- Every string anywhere inside a value (keys too).
local function strings(v, out)
	out = out or {}
	if type(v) == "string" then out[#out + 1] = v
	elseif type(v) == "table" then for k, x in pairs(v) do strings(k, out) strings(x, out) end end
	return out
end

-- Every text a frame and its children show: font strings, buttons' labels, edit boxes.
local function frameTexts(frame, out, seen)
	out, seen = out or {}, seen or {}
	if not frame or seen[frame] then return out end
	seen[frame] = true
	if frame.IsShown and not frame:IsShown() then return out end
	for _, r in ipairs({ frame:GetRegions() }) do
		if r.GetText and (not r.IsShown or r:IsShown()) then
			local t = r:GetText()
			if type(t) == "string" and t ~= "" then out[#out + 1] = t end
		end
	end
	if frame.GetText and frame.GetObjectType and frame:GetObjectType() == "EditBox" then
		local t = frame:GetText()
		if type(t) == "string" and t ~= "" then out[#out + 1] = t end
	end
	for _, c in ipairs({ frame:GetChildren() }) do frameTexts(c, out, seen) end
	return out
end

local function railIds()
	local out = {}
	for _, d in ipairs(Sh():DestList()) do out[#out + 1] = d.id end
	return out
end

local function pageKeys(dest)
	local out = {}
	for _, p in ipairs(Sh():PageList(dest)) do out[#out + 1] = p.key end
	return out
end

local function lineIds(lines)
	local out = {}
	for _, l in ipairs(lines or {}) do out[#out + 1] = l.id end
	return out
end

local function lineById(lines, id)
	for _, l in ipairs(lines or {}) do if l.id == id then return l end end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
describe("the reduced rail without a guild (SPEC-25 §9.1, Q154)", function()
	before_boot(outsider())

	it("/accord opens the window with Guilds, Personal and Settings only", function()
		Mock.Slash("/accord")
		truthy(A().Window:IsShown(), "the window opens without a guild")
		deepEq(railIds(), { "guilds", "personal", "settings" })
		deepEq(pageKeys("guilds"), { "discover", "discovered", "applications" })   -- My applications: M22.2
		eq(Sh().selected, "discover", "it opens on Discover")
		local settings = {}
		for _, p in ipairs(Sh():PageList("settings")) do settings[#settings + 1] = p.key end
		deepEq(settings, { "settings:settings", "settings:share", "settings:info" }, "no Community page")
		for _, id in ipairs({ "roster", "bank", "actions", "officers", "profile" }) do
			falsy(Sh().Visible(Sh().views[id]), id .. " never shows without a guild")
		end
		eq(A().Shell.StatusText(), "No guild: discover one", "no sync state without a guild")
		eq(Sh().Destination("guilds").icon, "groups", "the guild's icon (Q173)")
	end)

	it("the General page of Settings keeps only the look", function()
		Mock.Slash("/accord")
		Sh():Select("settings:settings")
		local f = A().SettingsView.frame
		notNil(f)
		truthy(f.lookCard:IsShown())
		for i, card in ipairs(f.cards) do
			if card ~= f.lookCard then falsy(card:IsShown(), "card " .. i .. " belongs to a guild") end
		end
	end)

	it("joining a guild brings the usual rail back; leaving it brings this one", function()
		Mock.Slash("/accord")
		Mock.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
		Mock.Advance(2)
		local rail = railIds()
		for _, id in ipairs(rail) do truthy(id ~= "guilds", "no Guilds destination in a guild") end
		truthy(Sh().Destination("guild") ~= nil)
		local has = {}
		for _, id in ipairs(rail) do has[id] = true end
		truthy(has.guild and has.home, "the guild's destinations are back")
		falsy(Sh().Visible(Sh().views.discover), "Discover is only without a guild")
		Mock.guild.Leave()
		Mock.Advance(2)
		truthy(A().Window:IsShown(), "the window stays and shows the guild-less home")
		deepEq(railIds(), { "guilds", "personal", "settings" })
	end)

	it("no notice and no main prompt without a guild", function()
		Mock.Slash("/accord")
		local prompt = A().MainPrompt.dialog
		falsy(prompt and prompt:IsShown())
		isNil(A().Notify:Post("personal", "cooldown", { key = "x", text = "test" }), "the notices belong to a guild (Q132)")
	end)
end)

describe("with the switch off", function()
	before_boot(outsider({ discovery = false }))

	it("nothing changes: the panel says you are not in a guild", function()
		Mock.Slash("/accord")
		falsy(A().Window:IsShown())
		falsy(Sh().Guildless())
		falsy(Sh().Visible(Sh().views.discover))
		falsy(Sh().Visible(Sh().views.discovered))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Discover (SPEC-25 §9.2)", function()
	before_boot(outsider())

	it("says how to ask before any request", function()
		Mock.Slash("/accord")
		local st = V():State()
		eq(st.panel.kind, "empty")
		eq(st.notes[1].text, "No guild discovered yet")
		truthy(V().frame.ask:IsShown(), "the target button: Bob is targeted")
		eq(V().frame.ask:GetLabel(), "Discover Bob-Stone's guild")
	end)

	it("a request opens the page (Q167), then shows the profile with the character's checks", function()
		falsy(A().Window:IsShown())
		truthy(D():Ask({ unit = "target" }))
		truthy(A().Window:IsShown(), "the request opened the window")
		eq(Sh().selected, "discover")
		eq(V():State().panel.kind, "asking")
		deliver("Bob-Stone", dataAnswer())
		local st = V():State()
		eq(st.panel.kind, "data")
		eq(st.card.name, "Accord")
		local wants = lineById(st.lines, "wantsYou")
		notNil(wants, "they look for the mage")
		contains(wants.text, "They are looking for your class: Mage")
		contains(wants.text, "Ranged DPS")
		local minL = lineById(st.lines, "minL")
		contains(minL.text, "not met")
		contains(minL.text, "you: level 10")
		eq(minL.icon, "close", "the cross and the word, not the colour alone")
		notNil(lineById(st.lines, "received"))
		local disc = lineById(st.lines, "discord")
		truthy(disc.copy, "Discord in a field to copy")
		eq(V().frame.panel.copyBox.url, "https://discord.gg/accord-guild")
	end)

	it("an unknown item level puts neither a check nor a cross", function()
		discover(nil, { minL = false, minI = 50 })
		local minI = lineById(V():State().lines, "minI")
		isNil(minI.icon)
		falsy(minI.text:find("met", 1, true))
	end)

	it("no answer: the game's information, honestly (DIS-09)", function()
		truthy(D():Ask({ unit = "target" }))
		Mock.Advance(16)
		local st = V():State()
		eq(st.panel.kind, "noanswer")
		contains(st.panel.game, "Accord")
		contains(st.panel.text, "does not mean")
	end)

	it("uses Accord but published nothing", function()
		truthy(D():Ask({ unit = "target" }))
		deliver("Bob-Stone", { k = "none", g = "Accord" })
		local st = V():State()
		eq(st.panel.kind, "none")
		eq(st.notes[1].text, "Accord uses Accord but has not published a profile.")
	end)

	it("asking the same player again shows the copy held and when to ask again", function()
		discover()
		V():Ask()
		local st = V():State()
		eq(st.panel.kind, "list", "the copy held")
		contains(st.panel.wait, "you can ask again in 10 min")
		eq(st.card.name, "Accord")
	end)

	it("the panel never offers to whisper a member, and shows no member's name (DIS-06)", function()
		discover()   -- the request opened the window
		truthy(V().frame:IsVisible())
		V():Redraw()
		local texts = frameTexts(V().frame)
		truthy(#texts > 5)
		local whisper = L()["NEW_WHISPER"]
		for _, t in ipairs(texts) do
			falsy(t:lower():find("whisper", 1, true), "no whisper: " .. t)
			if whisper then falsy(t:find(whisper, 1, true), t) end
			for _, m in ipairs(MEMBERS) do
				if m.name ~= "Bob" then falsy(t:find(m.name, 1, true), "no member's name: " .. t) end
			end
		end
		for _, l in ipairs(V():State().lines) do
			falsy(l.text:find("Bob", 1, true), "the player asked is no part of the profile")
		end
		Sh():Select("discovered")
		LV():Redraw()
		for _, t in ipairs(frameTexts(LV().frame)) do falsy(t:lower():find("whisper", 1, true), t) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Discovered guilds (SPEC-25 §9.3, Q147)", function()
	before_boot(outsider())

	it("a discovered guild stays listed after a reload, without the name of the player asked", function()
		discover()
		eq(Dd():Count(), 1)
		local found = Dd():Find("Accord").found
		local saved = A().Config.db.personal.discovered
		notNil(saved, "in the Personal file")
		for _, s in ipairs(strings(saved)) do
			falsy(s:find("Bob", 1, true), "never the name of the player asked: " .. s)
		end
		Mock.Reload()
		eq(Dd():Count(), 1, "still there after /reload")
		local e = Dd():Find("Accord")
		notNil(e)
		eq(e.p.sub, "Friendly raiders")
		eq(e.found, found)
		eq(e.h, GP().Print(e.p))
		Mock.Slash("/accord")
		Sh():Select("discovered")
		eq(#LV().rows, 1)
		eq(LV().rows[1].name, "Accord")
		eq(D():Held("Accord").h, e.h, "the request sends the fingerprint held")
	end)

	it("an entry edited by hand is made safe again at the next load", function()
		discover()
		Mock.Reload()
		local saved = A().Config.db.personal.discovered
		local id = next(saved)
		saved[id].p.on, saved[id].p.roster = true, { "Bob" }
		saved[id].st = { a7 = 30, m = 50, names = { "Bob" } }
		saved["junk"] = { g = 5 }
		Mock.Reload()
		eq(Dd():Count(), 1)
		local e = Dd():Get(id)
		isNil(e.p.on); isNil(e.p.roster); isNil(e.st.names)
	end)

	it("keeps at most 100 guilds with the switch `catalog` off: the oldest leaves", function()
		A().Features.catalog = false
		for i = 1, 101 do
			Mock.Advance(1)
			truthy(Dd():Put({ g = "Guild " .. i, f = "Horde", p = profile(), got = GetServerTime() }))
		end
		eq(Dd():Count(), 100)
		isNil(Dd():Find("Guild 1"), "the oldest left")
		notNil(Dd():Find("Guild 101"))
	end)

	it("a click on a row opens its profile on Discover; Remove asks twice", function()
		discover()   -- the request opened the window
		Sh():Select("discovered")
		local id = LV().rows[1].id
		truthy(V():Open(id))
		eq(Sh().selected, "discover")
		eq(V():State().panel.kind, "list")
		Sh():Select("discovered")
		local ok, why = LV():Remove(id)
		falsy(ok); eq(why, "armed")
		eq(Dd():Count(), 1, "the first click asks")
		truthy(LV():Remove(id))
		eq(Dd():Count(), 0)
		eq(#LV().rows, 0)
	end)

	it("filters from Guild Finder's model, all off by default", function()
		Dd():Put({ g = "Open Mages", f = "Horde", p = profile({ rec = 1, want = { [0] = 15 } }), got = GetServerTime() })
		Dd():Put({ g = "Closed Club", f = "Horde", p = profile({ rec = 0, want = false, newb = false }), got = GetServerTime() })
		Dd():Put({ g = "Healers Only", f = "Horde", p = profile({ rec = 2, want = { [5] = 2 }, lang1 = 1, lang = 1, minL = false }),
			got = GetServerTime() })
		eq(DM().Count(LV():Filters()), 0)
		eq(#LV():Rows(), 3)
		LV():ToggleFilter("recruiting")
		eq(#LV():Rows(), 2, "the closed guild hides")
		LV():ToggleFilter("myClass")
		local rows = LV():Rows()
		eq(#rows, 1, "only the guild that wants mages")
		eq(rows[1].name, "Open Mages")
		LV():ResetFilters()
		LV():SetFilter("langs", 16)   -- Italian
		eq(#LV():Rows(), 2)
		for _, r in ipairs(LV():Rows()) do truthy(r.name ~= "Healers Only", "English only") end
		LV():ResetFilters()
		LV():ToggleFilter("reqs")
		eq(#LV():Rows(), 1, "level 10 meets only the guild without a minimum")
		LV():ResetFilters()
		LV():SetFilter("days", 2)   -- Tuesday, local time = UTC in the tests
		eq(#LV():Rows(), 0, "Monday and Wednesday only")
	end)

	it("an entry not renewed for 30 days has its age in the warning colour", function()
		discover()
		Mock.Advance(31 * 86400)
		local rows = DM().Rows(Dd():List(), { now = GetServerTime() })
		truthy(rows[1].stale)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the members' read-only Public profile (Q159)", function()
	before_boot(member())

	it("says Not published while the guild has no profile", function()
		Mock.Slash("/accord")
		truthy(Sh().Visible(Sh().views.profile))
		Sh():Select("profile")
		local st = MV():State()
		eq(st.notes[1].text, "This is what players outside the guild see")
		eq(st.notes[2].text, "Not published")
		isNil(st.card)
	end)

	it("shows exactly the answer an outsider receives, without the outsider's checks", function()
		local rec = { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(), on = true, pub = 31,
			first = 1767225600, upd = 1767312000, v = 1 }
		for k, v in pairs(profile({ first = false, upd = false, v = false })) do rec[k] = v end
		truthy(GP().ValidRecord(rec))
		A().Store:Records("gprofile")["profile"] = rec
		Mock.Slash("/accord")
		Sh():Select("profile")
		local st = MV():State()
		notNil(st.card)
		local answer = GP().Answer(rec, nil)
		deepEq(st.answer.p, answer.p, "the closed list of the public parts")
		isNil(lineById(st.lines, "wantsYou"))
		isNil(lineById(st.lines, "received"))
		isNil(lineById(st.lines, "minL").icon, "no check for the member")
		isNil(st.card.contact, "Contact is off by default (Q142)")
		falsy(Sh().Visible(Sh().views.discover))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the model (Guild Finder's filters and checks)", function()
	before_boot(outsider())

	it("requirements: unknown is neither met nor failed", function()
		local r = DM().Requirements({ minL = 20, minI = 100 }, { level = 25 })
		eq(r.levelOk, true); isNil(r.ilvlOk); isNil(r.ok)
		eq(DM().Requirements({ minL = 20 }, { level = 10 }).ok, false)
		eq(DM().Requirements({}, {}).ok, true)
	end)

	it("time windows over midnight", function()
		truthy(DM().Overlap(1320, 60, 0, 30))
		falsy(DM().Overlap(600, 700, 700, 800), "touching is not overlapping")
		local s = DM().Sanitize({ timeFrom = 1200, timeTo = 1300, roles = 15, bogus = 1 }, { classID = 8 })
		eq(s.roles, 8, "a mage plays only ranged")
		isNil(s.bogus)
		eq(DM().Count(s), 2)
		truthy(DM().Matches(s, { rec = 1, want = { [8] = 8 }, days = 1, t0 = 1140, t1 = 1260 }, { player = { classID = 8 } }))
		falsy(DM().Matches(s, { rec = 1, want = { [8] = 8 }, days = 1, t0 = 600, t1 = 700 }, { player = { classID = 8 } }))
	end)

	it("a closed guild never looks for your class", function()
		eq(DM().WantedRoles({ rec = 0, want = { [8] = 8 } }, { classID = 8 }), 0)
		eq(DM().WantedRoles({ rec = 1, want = { [0] = 15 } }, { classID = 8 }), 8)
	end)
end)
