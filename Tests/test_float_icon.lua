-- The floating notification icon (issue #529; SPEC-25 §9.4, §15.9). Its done-when:
--   * who sees which icon: the GM and the officers (switch `applications`) the guild emblem, a player without a guild
--     (switch `discovery`) the Guild Finder artwork; a member gets the bell (issue #846) while a notice is not seen yet;
--   * the badge counts the applications waiting (officers) and the answers not seen yet (without a guild);
--   * left click opens or closes Accord (officers) or Guilds > Discover (without a guild); right click the quick list;
--   * Invite goes through Reach; Decline asks first (the dialog of the Applications page);
--   * the applications waiting are an Action Center row and a line of the minimap tooltip.
-- Also: Shift-drag and the saved place, hidden in combat, the settings, the Guilds destination's artwork.
local function A() return AzerothAccord end
local function F() return AzerothAccord.FloatIcon end
local function M() return AzerothAccord.FloatIconModel end
local function I() return AzerothAccord.AppInbox end
local function D() return AzerothAccord.AppDesk end
local function Sh() return AzerothAccord.Shell end

local FEATURES = { discovery = true, applications = true, actions = true }
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C" },
}

local function officer(rank, features)
	return function(Mk)
		Mk.features = features or FEATURES
		Mk.player.name, Mk.player.guid = "Olga", "Player-1-0000A002"
		Mk.guild.Set{ name = "Accord", myRank = rank or 1, members = MEMBERS }
	end
end

local function outsider(features)
	return function(Mk)
		Mk.features = features or FEATURES
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", "Player-1-0000A001", 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
	end
end

local function app(over)
	local m = { k = "a", id = "0a0b0c0d", g = "Accord", c = 8, lv = 20, ro = 8, m = "Hello, I would like to join.",
		at = GetServerTime(), ac = "abcdef01" }
	for k, v in pairs(over or {}) do m[k] = v end
	return m
end

local function deliver(sender, fields)
	fields.t = "GAPPLY"
	local text = assert(A().Codec:Encode("GAPPLY", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function putProfile()
	A().Store:Records("gprofile")["profile"] = { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(),
		on = true, pub = 31, first = 1767225600, upd = 1767312000, v = 1, sub = "Friendly raiders",
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16, pace = 2,
		tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2 }, newb = true, minL = 1, minI = 0 }
end

-- Two open applications: Seeker and Tom.
local function two()
	putProfile()
	deliver("Seeker-Far", app({ at = GetServerTime() - 60 }))
	deliver("Tom-Far", app({ id = "22222222", ac = "abcdef03", c = 5, ro = 2 + 8, lv = 30, m = "A priest." }))
end

-- The guild-less player's own applications: `n` answers not seen yet, and one still waiting.
local function mine(n)
	A().Applications:List()
	local list = A().Config.db.personal.applications.list
	local now = GetServerTime()
	for i = 1, n do
		local id = ("0000000%d"):format(i)
		list[id] = { id = id, gid = "Guild" .. i, g = "Guild " .. i, who = "Seeker", at = now - i * 60, st = "declined",
			su = now, unseen = true }
	end
	list["0000abcd"] = { id = "0000abcd", gid = "Waiting", g = "Waiting guild", who = "Seeker", at = now, st = "sent" }
end

local function tooltip()
	local tip = { lines = {} }
	function tip:AddLine(t) self.lines[#self.lines + 1] = t end
	Sh().FillTooltip(tip)
	return table.concat(tip.lines, "\n")
end

local function badge() return F().frame.badge:IsShown() and F().frame.badge.label:GetText() or "" end

---------------------------------------------------------------------------------------------------------------------
describe("who sees which icon", function()
	describe("an officer", function()
		before_boot(officer())
		it("has the officers' icon, with the guild emblem, only while an application waits (the default)", function()
			eq(M().Mode(), "officer")
			falsy(F():IsShown(), "nothing waits: hidden")
			local _, why = F():ShouldShow()
			eq(why, "idle")
			two()
			truthy(F():IsShown())
			truthy(F().frame.emblem:IsShown()); falsy(F().frame.art:IsShown())
			eq(F().frame.emblem.drawn.emblem ~= nil or F().frame.emblem.drawn.initial ~= nil, true)
		end)
		it("with Only when something is pending off it stays on screen", function()
			truthy(A().SettingsModel.Set("floatPending", false))
			truthy(F():IsShown())
			truthy(A().SettingsModel.Visible("floatPending"))
		end)
		it("Notification icon on screen off hides it", function()
			two()
			truthy(A().SettingsModel.Set("floatIcon", false))
			falsy(F():IsShown())
			local _, why = F():ShouldShow()
			eq(why, "off")
		end)
	end)

	describe("a member (the bell, issue #846)", function()
		before_boot(officer(3))
		local function post(key)
			return A().Notify:Post("personal", "cooldown", { key = key, text = "FLOAT_TIP_NONE" })
		end
		it("has no officers' or guild-less face, but a bell while a notice is unseen", function()
			isNil(M().Mode())
			eq(M().Face(), "bell")
			falsy(F():IsShown(), "no notice: no bell")
			local _, why = F():ShouldShow()
			eq(why, "idle")
			notNil(post("b1"))
			truthy(F():IsShown())
			truthy(F().frame.bell:IsShown()); falsy(F().frame.emblem:IsShown()); falsy(F().frame.art:IsShown())
			falsy(F().frame.chip:IsShown())
			eq(badge(), "1")
		end)
		it("counts only the notices not seen yet, and a click opens the Notices page", function()
			post("b1")
			eq(badge(), "1")
			local first = A().Notify:Entries(true)[1]
			truthy(A().Notify:MarkRead(first))
			falsy(F():IsShown(), "seen: no count")
			post("b2")
			eq(badge(), "1")
			eq(M().Click("bell", "LeftButton"), "notices")
			eq(M().Click("bell", "RightButton"), "notices")
			eq(F():Click("LeftButton"), "notices")
			A().Notify:MarkAllRead()
			falsy(F():IsShown(), "all seen: the bell goes away")
		end)
		it("the tooltip lists the counts by module", function()
			post("b1")
			local n, groups = M().Notices()
			eq(n, 1); eq(groups[1].module, "personal"); eq(groups[1].count, 1)
			local tip = M().Tooltip("bell", 1)
			eq(#tip >= 4, true)
		end)
		it("is hidden by the setting and has its switch", function()
			post("b1")
			truthy(A().SettingsModel.Visible("floatIcon"))
			falsy(A().SettingsModel.Visible("floatPending"), "the officers' switch")
			truthy(A().SettingsModel.Set("floatIcon", false))
			falsy(F():IsShown())
		end)
	end)

	describe("an officer with a notice", function()
		before_boot(officer(1))
		it("keeps the officers' face and gets the count on a small bell chip", function()
			two()
			A().Notify:Post("personal", "cooldown", { key = "o1", text = "FLOAT_TIP_NONE" })
			eq(M().Face(), "officer")
			truthy(F().frame.emblem:IsShown()); falsy(F().frame.bell:IsShown())
			truthy(F().frame.chip:IsShown())
			eq(F().frame.chip.badge.label:GetText(), tostring(M().Notices()), "the notices not seen, the application notice too")
			eq(badge(), "2", "the main badge is still the applications")
		end)
	end)

	describe("an officer with applications off", function()
		before_boot(officer(1, { discovery = true, applications = false, actions = true }))
		it("has no officers' face (it is a bell player now)", function()
			isNil(M().Mode())
			eq(M().Face(), "bell")
			falsy(F():IsShown(), "no notice: no bell")
		end)
	end)

	describe("a player without a guild", function()
		before_boot(outsider())
		it("has the Guild Finder icon at once, with its artwork", function()
			eq(M().Mode(), "guildless")
			truthy(F():IsShown())
			truthy(F().frame.art:IsShown()); falsy(F().frame.emblem:IsShown())
			eq(F().frame.art:GetTexture(), A().Assets.logos.guild_finder_128.path)
			truthy(A().SettingsModel.Visible("floatIcon"))
			falsy(A().SettingsModel.Visible("floatPending"), "the officers' switch")
		end)
		it("the Guilds destination of the rail shows the artwork", function()
			Mock.Slash("/accord")
			local item = Sh().content.rail.items.guilds
			notNil(item.art)
			eq(item.art:GetTexture(), A().Assets.logos.guild_finder_64.path)
			falsy(item.icon:IsShown(), "the glyph is not drawn")
		end)
	end)

	describe("a player without a guild, discovery off", function()
		before_boot(outsider({ discovery = false, applications = false }))
		it("has no icon", function()
			isNil(M().Mode())
			falsy(F():IsShown())
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the badge", function()
	it("says the count, 99+ above 99, nothing under 1", function()
		eq(M().Badge(0), ""); eq(M().Badge(7), "7"); eq(M().Badge(150), "99+"); eq(M().Badge(nil), "")
	end)

	describe("of an officer", function()
		before_boot(officer())
		it("counts the applications waiting; a declined one leaves it", function()
			two()
			eq(F():Count(), 2); eq(badge(), "2")
			truthy(D():Decline("22222222", true))
			eq(badge(), "1")
		end)
	end)

	describe("of a player without a guild", function()
		before_boot(outsider())
		it("counts the answers not seen yet", function()
			mine(2)
			F():Refresh()
			eq(F():Count(), 2); eq(badge(), "2")
			A().Applications:MarkSeen("00000001")
			eq(badge(), "1")
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the clicks", function()
	it("are routed by face and button", function()
		eq(M().Click("officer", "LeftButton"), "toggle")
		eq(M().Click("officer", "RightButton"), "list")
		eq(M().Click("guildless", "LeftButton"), "discover")
		eq(M().Click("guildless", "RightButton"), "list")
		isNil(M().Click(nil, "LeftButton"))
	end)

	describe("of an officer", function()
		before_boot(officer())
		it("left click opens and closes Accord; right click the quick list, newest first", function()
			two()
			eq(F():Click("LeftButton"), "toggle")
			truthy(Sh():IsShown())
			F():Click("LeftButton")
			falsy(Sh():IsShown())
			eq(F():Click("RightButton"), "list")
			truthy(F().list:IsShown())
			eq(F().view.total, 2)
			eq(F().list.rows[1].name:GetText(), "Tom-Far")
			contains(F().list.rows[1].line:GetText(), "Priest, level 30")
			truthy(F().list.rows[1].invite:IsShown())
			eq(F().list.all.label:GetText(), "Open all applications")
			F():Click("RightButton")
			falsy(F().list:IsShown(), "a second right click closes it")
		end)
		it("Open all applications opens Officers > Applications", function()
			two()
			F():ShowList()
			F():OpenAll()
			falsy(F().list:IsShown())
			eq(Sh().selected, "officers")
			eq(A().OfficersView.pageId, "applications")
		end)
	end)

	describe("of a player without a guild", function()
		before_boot(outsider())
		it("left click opens Guilds > Discover; right click lists the applications, the new answers first", function()
			mine(1)
			eq(F():Click("LeftButton"), "discover")
			eq(Sh().selected, "discover")
			Sh():Toggle()
			F():Click("RightButton")
			truthy(F().list:IsShown())
			eq(F().view.total, 2)
			contains(F().list.rows[1].name:GetText(), "Guild 1")
			contains(F().list.rows[1].name:GetText(), "New")
			falsy(F().list.rows[1].invite:IsShown(), "no Invite on the player's own list")
			eq(F().list.all.label:GetText(), "Open my applications")
			F():OpenAll()
			eq(Sh().selected, "applications")
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Invite and Decline from the quick list", function()
	before_boot(officer())

	it("Invite sends the game's guild invitation through Reach", function()
		two()
		F():ShowList()
		F().list.rows[2].invite:Click()
		eq(Mock.guild.invites[1], "Seeker-Far")
	end)

	it("Decline asks first: nothing is declined until the officer confirms", function()
		two()
		F():ShowList()
		F().list.rows[1].decline:Click()
		eq(A().AppDeskView.pendingDecline, "22222222")
		eq(I():Get("22222222").st, "received", "the question alone declines nothing")
		A().AppDeskView:ConfirmDecline()
		eq(I():Get("22222222").st, "declined")
		eq(F().view.total, 1, "the list follows")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Action Center and the minimap tooltip", function()
	describe("of an officer", function()
		before_boot(officer())
		it("one row while applications wait; it opens the Applications page", function()
			eq(#D().ActionRows(), 0)
			two()
			local rows = D().ActionRows()
			eq(#rows, 1)
			eq(rows[1].title, "Guild applications waiting for an answer: 2")
			eq(rows[1].urgency, 2)
			A().Actions:Refresh()
			local found
			for _, r in ipairs(A().Actions:Rows()) do if r.provider == "apps" or r.title == rows[1].title then found = r end end
			notNil(found, "the row is in the Action Center")
			A().Actions:Open(found)
			eq(A().OfficersView.pageId, "applications")
		end)
		it("the minimap tooltip has a line", function()
			falsy(tooltip():find("waiting for an answer"))
			two()
			contains(tooltip(), "Applications waiting for an answer: 2")
		end)
	end)

	describe("of a member", function()
		before_boot(officer(3))
		it("no row and no line", function()
			eq(#D().ActionRows(), 0)
			falsy(tooltip():find("waiting for an answer"))
		end)
	end)

	describe("of a player without a guild", function()
		before_boot(outsider())
		it("the minimap tooltip says the new answers", function()
			mine(1)
			contains(tooltip(), "New answers to your applications: 1")
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the tooltip, Shift-drag and combat", function()
	before_boot(outsider())

	it("the tooltip says the actions and the count", function()
		mine(1)
		local lines = M().Tooltip("guildless", F():Count())
		eq(lines[1], "Guild Finder")
		eq(lines[2].text, "New answers to your applications: 1")
		eq(lines[3].text, "Left click: discover guilds")
		eq(lines[4].text, "Right click: your applications")
		eq(lines[5].text, "Shift-drag: move the icon")
		eq(M().Tooltip("officer", 0)[2].text, "No application is waiting.")
	end)

	it("only Shift-drag moves it; the place is saved for this character", function()
		local f = F().frame
		Mock.RunScript(f, "OnDragStart")
		falsy(F().dragging, "a plain drag does not move it")
		Mock.world.shift = true
		Mock.RunScript(f, "OnDragStart")
		truthy(F().dragging)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -50)
		Mock.RunScript(f, "OnDragStop")
		Mock.world.shift = false
		local pos = A().Config:Get("char.ui.floatPos")
		eq(pos.point, "TOPLEFT"); eq(pos.x, 40); eq(pos.y, -50)
	end)

	it("is hidden in combat and back after", function()
		truthy(F():IsShown())
		Mock.Fire("PLAYER_REGEN_DISABLED")
		falsy(F():IsShown())
		Mock.Fire("PLAYER_REGEN_ENABLED")
		truthy(F():IsShown())
	end)
end)
