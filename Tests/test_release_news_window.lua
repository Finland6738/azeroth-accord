-- The news window (issue #753, SPEC-04 §11, docs/specs/ui-style.md §9.20): when it opens by itself, the card, the pages, the
-- logo behind the text and the Info page's card. The data is tested in Tests/test_release_news.lua.
local function A() return AzerothAccord end
local function W() return AzerothAccord.ReleaseNewsWindow end
local function U() return AzerothAccord.Updates end
local function Notify() return AzerothAccord.Notify end
local function Shell() return AzerothAccord.Shell end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local MIDNIGHT = 1767225600   -- 2026-01-01 00:00:00, the computer's clock of the mock
local function clockAt(hour) Mock.SetServerTime(MIDNIGHT + 10 * 86400 + hour * 3600) end

local function member(M) M.guild.Set{ name = "Accord", myRank = 3 } M.world.firstRun = true end

-- The version this client says it runs.
local function runs(version)
	local get = C_AddOns.GetAddOnMetadata
	C_AddOns.GetAddOnMetadata = function(name, field)
		if name == "AzerothAccord" and field == "Version" then return version end
		return get(name, field)
	end
end

local function settle() Mock.Advance(Notify().LOGIN_MAX + Notify().TICK + 10) end

-- The releases of these tests, with words of their own, whatever the addon keeps today: 1.0.1 with two pieces, 1.0.0 with
-- five and 0.30.0 with four. Asked for again after a /reload, which reads the addon's files again.
local function releases()
	local words = L()
	local function piece(id, icon, title, open, name)
		rawset(words, "RN_TEST_" .. id .. "_T", title)
		rawset(words, "RN_TEST_" .. id, "What is new about " .. title .. ".")
		return { icon = icon, title = "RN_TEST_" .. id .. "_T", text = "RN_TEST_" .. id, open = open, name = name }
	end
	local start = piece("START", "upload", "Everyone updates, from zero")
	local menu = piece("MENU", "tune", "Pages in a menu at the side", "settings:settings", "NAV_SETTINGS")
	local events = piece("EVENTS", "calendar_month", "Groups is now Events", "groups", "NAV_GROUPS")
	local avail = piece("AVAIL", "schedule", "Availability has moved", "availability", "VIEW_AVAILABILITY")
	local narrow = piece("NARROW", "list_alt", "Lists in a narrow window", "professions", "PAGE_RECIPES")
	local price = piece("PRICE", "storefront", "Auction prices in the Market", "market", "VIEW_MARKET")
	local left = piece("LEFT", "person_off", "Likes of who left are deleted")
	local list = A().ReleaseNews.RELEASES
	for i = #list, 1, -1 do list[i] = nil end
	list[1] = { version = "1.0.1", items = { price, left } }
	list[2] = { version = "1.0.0", items = { start, menu, events, avail, narrow } }
	list[3] = { version = "0.30.0", items = { menu, events, start, start } }
end

-- The state of an account that updates: `seen` was the last release whose news it learned, `version` runs now.
local function updated(seen, version)
	settle()
	releases()
	A().Config:Set("account.seenVersion", seen)
	runs(version or "v1.0.0")
end

local function frame() return W().frame end
local function shown() return W():IsShown() end
local function esc()   -- what the client's Esc does: it hides the visible frames of the list
	for _, name in ipairs({ unpack(UISpecialFrames) }) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then f:Hide() end
	end
end
local function tip(owner)
	Mock.RunScript(owner, "OnEnter")
	local lines = A().Widgets.Tooltip.Lines()
	Mock.RunScript(owner, "OnLeave")
	return lines[1]
end
local function titles(f)
	local out = {}
	for _, row in ipairs(f.rows) do if row:IsShown() then out[#out + 1] = row.title:GetText() end end
	return out
end

describe("when it opens by itself", function()
	before_boot(member)

	it("opens once, marks the release seen when it opens, and not twice after a /reload", function()
		updated("0.29.0")
		falsy(shown())
		truthy(U():WhatsNew())
		truthy(shown())
		eq(A().Config:Get("account.seenVersion"), "1.0.0", "marked when it opens")
		falsy(U():WhatsNew(), "asked once")
		esc()
		falsy(shown())
		Mock.Reload()
		releases()
		runs("v1.0.0")
		settle()
		falsy(shown(), "not again after a /reload")
	end)

	it("comes by itself with the check of the notices, once the player is in a guild and quiet", function()
		Mock.Advance(Notify().LOGIN_MAX + 5)
		releases()
		A().Config:Set("account.seenVersion", "0.29.0")
		runs("v1.0.0")
		falsy(shown())
		Mock.Advance(Notify().TICK + 1)
		truthy(shown())
	end)

	it("does not come at a first install, which has seen its own release", function()
		T.boot(function(M) member(M) runs("v1.0.0") end)
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
		settle()
		falsy(shown())
	end)

	it("does not come in the demo, and comes when the demo is over", function()
		updated("0.29.0")
		Mock.Slash("/accord demo")
		truthy(A().Demo:IsActive())
		falsy(U():WhatsNew())
		falsy(shown())
		eq(A().Config:Get("account.seenVersion"), "0.29.0", "not marked: the player has not seen it")
		Mock.Slash("/accord demo")
		A().Window:Close()   -- the demo opened the Accord window: the news wait for it, as for any window
		Mock.Advance(W().RETRY * 3)
		truthy(shown())
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
	end)

	it("is governed by the switch of the notice: off, it does not open and the release is marked seen", function()
		updated("0.29.0")
		A().Config.db.account.settings.notify.update.off = { whatsnew = true }
		falsy(U():WhatsNew())
		falsy(shown())
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
		-- the news stay in the Info page
		truthy(Shell():OpenView("settings:info"))
		eq(#A().SettingsView.frame.info.news, #A().ReleaseNews.Newest().items)
	end)

	it("says nothing for the same release, an older one or a version that is not a release", function()
		updated("1.0.0")
		for _, version in ipairs({ "v1.0.0", "v0.30.0", "@project-version@", "v1.0.0-3-gabc" }) do
			runs(version)
			falsy(U():WhatsNew(), version)
		end
		falsy(shown())
	end)

	it("marks seen a release that has no news, or an empty entry, without a window", function()
		updated("1.0.1", "v1.0.1")
		runs("v1.0.2")
		falsy(U():WhatsNew(), "no news for 1.0.2 that were not seen")
		eq(A().Config:Get("account.seenVersion"), "1.0.2")
		falsy(shown())
		table.insert(A().ReleaseNews.RELEASES, 1, { version = "1.0.3", items = {} })
		runs("v1.0.3")
		falsy(U():WhatsNew(), "an entry with no pieces")
		eq(A().Config:Get("account.seenVersion"), "1.0.3")
		falsy(shown())
	end)

	it("a copy from the repository counts as its release: the news of the next one, not built, wait", function()
		updated("0.29.0", "v0.30.0+dev")
		truthy(U():WhatsNew())
		eq(#frame().releases, 1)
		eq(frame().releases[1].version, "0.30.0", "1.0.0 is not out")
		eq(A().Config:Get("account.seenVersion"), "0.30.0")
	end)

	it("shows every kept release newer than the last seen, newest first, one page each", function()
		updated("0.29.0")
		truthy(U():WhatsNew())
		eq(#frame().releases, 2)
		eq(frame().releases[1].version, "1.0.0")
		eq(frame().releases[2].version, "0.30.0")
		esc()
		A().Config:Set("account.seenVersion", "0.30.0")
		W():Close()
		A().Config:Set("account.seenVersion", "0.30.0")
		Mock.Reload()
		releases()
		runs("v1.0.0")
		A().Config:Set("account.seenVersion", "0.30.0")
		truthy(U():WhatsNew())
		eq(#frame().releases, 1, "one release, one page")
	end)
end)

describe("when something is in the way", function()
	before_boot(member)

	local function fight()
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
	end
	local function peace()
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
	end

	it("waits in combat and opens when it is over", function()
		updated("0.29.0")
		fight()
		truthy(U():WhatsNew())
		falsy(shown())
		eq(A().Config:Get("account.seenVersion"), "0.29.0", "not marked: it did not open")
		Mock.Advance(60)
		falsy(shown())
		peace()
		Mock.Advance(Notify().RELEASE_COMBAT + 1)
		truthy(shown())
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
	end)

	it("waits in an instance, a battleground and an arena", function()
		for _, kind in ipairs({ "party", "raid", "pvp", "arena" }) do
			T.boot(member)
			updated("0.29.0")
			Mock.world.inInstance, Mock.world.instanceType = true, kind
			Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
			truthy(U():WhatsNew(), kind)
			falsy(shown(), kind)
			Mock.world.inInstance, Mock.world.instanceType = false, nil
			Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
			Mock.Advance(Notify().RELEASE_INSTANCE + 1)
			truthy(shown(), kind .. " is over")
		end
	end)

	it("waits in the quiet hours", function()
		updated("0.29.0")
		A().Config.db.account.settings.quiet.on = true
		clockAt(2)
		truthy(U():WhatsNew())
		falsy(shown())
		Mock.Advance(Notify().TICK * 2)
		falsy(shown())
		clockAt(9)
		Mock.Advance(Notify().TICK + 1)
		truthy(shown())
	end)

	it("does not open over the Accord window: it tries every 5 seconds, ten times, then leaves it for the next login", function()
		updated("0.29.0")
		truthy(Shell():OpenView("roster"))
		truthy(Shell():IsShown())
		eq(W().Busy(), "window")
		truthy(U():WhatsNew())
		falsy(shown())
		Mock.Advance(W().RETRY * W().RETRIES + 20)
		falsy(shown(), "ten tries and no more")
		eq(A().Config:Get("account.seenVersion"), "0.29.0", "left for the next login")
		A().Window:Close()
		Mock.Advance(Notify().TICK * 3)
		falsy(shown(), "it does not ask again in this session")
		Mock.Reload()
		releases()
		runs("v1.0.0")
		settle()
		truthy(shown(), "the next login")
	end)

	it("opens when what was in the way goes within the tries", function()
		updated("0.29.0")
		truthy(Shell():OpenView("roster"))
		truthy(U():WhatsNew())
		Mock.Advance(W().RETRY * 4 + 1)
		falsy(shown())
		A().Window:Close()
		Mock.Advance(W().RETRY + 1)
		truthy(shown())
	end)

	it("does not open over a dialog of Accord, such as the Welcome card, nor over a window of the game", function()
		updated("0.29.0")
		A().CopyBox:Open("text", "title")
		eq(W().Busy(), "dialog")
		A().CopyBox:Hide()
		Mock.RunOnUpdate(0.1)
		isNil(W().Busy())
		for _, name in ipairs(W().GAME_WINDOWS) do
			local game = CreateFrame("Frame", name, UIParent)
			game:Show()
			eq(W().Busy(), "game", name)
			game:Hide()
			_G[name] = nil
		end
		isNil(W().Busy())
	end)
end)

describe("the window", function()
	before_boot(member)

	local function open()
		updated("0.29.0")
		truthy(U():WhatsNew())
		return frame()
	end

	it("is a dialog over the game's veil, 640 wide, closed by Esc and by the cross, and takes no key", function()
		local f = open()
		eq(f.card:GetWidth(), 640)
		truthy(f.veil)
		local listed = false
		for _, name in ipairs(UISpecialFrames) do listed = listed or name == W().NAME end
		truthy(listed, "Esc closes it")
		falsy(f:IsKeyboardEnabled())
		isNil(f:GetScript("OnKeyDown"))
		for _, region in ipairs({ f.close, f.next, f.prev, f.done }) do falsy(region:IsKeyboardEnabled()) end
		esc()
		falsy(shown())
		U():WhatsNew()
		Mock.RunScript(f.close, "OnClick")
		falsy(shown())
		eq(#Mock.errors, 0)
	end)

	it("says the addon, the release and What is new, and has one row for each piece with its icon, title and line", function()
		local f = open()
		eq(f.eyebrow:GetText(), "AZEROTH ACCORD · 1.0.0")
		eq(f.heading:GetText(), L()["ABOUT_WHATSNEW"])
		deepEq(titles(f), { "Everyone updates, from zero", "Pages in a menu at the side", "Groups is now Events", "Availability has moved",
			"Lists in a narrow window" })
		local row = f.rows[3]
		eq(row.text:GetText(), L()["RN_TEST_EVENTS"])
		truthy(row.icon:IsShown())
		local l, r = A().Assets.IconCoords("calendar_month", true)
		eq(Mock.Look(row.icon).texCoord[1], l)
		eq(Mock.Look(row.icon).texCoord[2], r)
	end)

	it("has a page for each release: the dots, the arrow back, the arrow on, and a check on the last page", function()
		local f = open()
		eq(f.page, 1)
		truthy(f.dots[1]:IsShown() and f.dots[2]:IsShown())
		falsy(f.dots[3]:IsShown(), "one dot for each release")
		eq(f.dots[1]:GetWidth(), 12, "the open one is larger")
		eq(f.dots[2]:GetWidth(), 10)
		truthy(f.next:IsShown())
		falsy(f.done:IsShown())
		truthy(f.prev:IsShown())
		falsy(f.prev:IsEnabled(), "the first page has no way back")
		eq(tip(f.next), "Next")
		Mock.RunScript(f.next, "OnClick")
		eq(f.page, 2)
		eq(f.eyebrow:GetText(), "AZEROTH ACCORD · 0.30.0")
		deepEq(titles(f), { "Pages in a menu at the side", "Groups is now Events", "Everyone updates, from zero", "Everyone updates, from zero" })
		truthy(f.prev:IsEnabled())
		falsy(f.next:IsShown())
		truthy(f.done:IsShown(), "the last page ends with Done")
		eq(tip(f.prev), "Back")
		eq(tip(f.done), "Done")
		eq(f.dots[2]:GetWidth(), 12)
		Mock.RunScript(f.prev, "OnClick")
		eq(f.page, 1)
		Mock.RunScript(f.next, "OnClick")
		Mock.RunScript(f.done, "OnClick")
		falsy(shown())
		-- a page always starts at the first
		truthy(W():OpenAll())
		eq(f.page, 1)
	end)

	it("has no dots and no arrows with one release, only the check", function()
		updated("0.30.0")
		truthy(U():WhatsNew())
		local f = frame()
		eq(#f.releases, 1)
		for _, dot in ipairs(f.dots) do falsy(dot:IsShown()) end
		falsy(f.next:IsShown())
		falsy(f.prev:IsShown())
		truthy(f.done:IsShown())
	end)

	it("opens the page a piece talks about, from an icon with a tooltip that names it, and closes", function()
		local f = open()
		local row = f.rows[3]
		falsy(f.rows[1].open:IsShown(), "the change-over has no page for a member")
		truthy(row.open:IsShown())
		eq(tip(row.open), "Open Events")
		eq(tip(f.rows[2].open), "Open Settings")
		eq(tip(f.rows[4].open), "Open Availability")
		eq(tip(f.rows[5].open), "Open Recipes")
		Mock.RunScript(row.open, "OnClick")
		falsy(shown(), "the window closes")
		truthy(Shell():IsShown())
		eq(Shell().selected, "groups")
		-- a piece that is not about a page has no button
		W():OpenAll()
		eq(tip(f.rows[1].open), "Open Market")
		falsy(f.rows[2].open:IsShown())
		W():ShowPage(3)
		truthy(f.rows[1].open:IsShown())
		falsy(f.rows[3].open:IsShown())
		falsy(f.rows[4].open:IsShown())
		eq(tip(f.rows[1].open), "Open Settings")
	end)

	it("opens by hand with every kept release, whatever was seen, the newest first", function()
		updated("1.0.0")
		falsy(U():WhatsNew())
		truthy(W():OpenAll())
		local f = frame()
		truthy(shown())
		eq(#f.releases, 3)
		eq(f.releases[1].version, "1.0.1")
		eq(f.eyebrow:GetText(), "AZEROTH ACCORD · 1.0.1")
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
	end)

	it("keeps the card as tall as its tallest page, so that the arrows do not move, and grows for a long line", function()
		local f = open()
		local height = f.card:GetHeight()
		truthy(height >= 80 + 5 * 68 + 20 + 44 + 24, "five pieces fit")
		W():ShowPage(2)
		eq(f.card:GetHeight(), height)
		for _, row in ipairs(f.rows) do row.text.GetStringHeight = function() return 3 * 16 end end   -- a line that needs three lines
		esc()
		W():OpenAll()
		truthy(f.card:GetHeight() > height, "it grows when a line needs three lines")
		for _, row in ipairs(f.rows) do
			if row:IsShown() then truthy(row:GetHeight() >= 3 * 16 + 18, "the row holds its line") end
		end
	end)

	it("shows a release of four pieces alone as before the fifth row: no empty row, the card as tall as four", function()
		updated("0.29.0", "v0.30.0")
		truthy(U():WhatsNew())
		local f = frame()
		falsy(f.rows[5]:IsShown())
		eq(f.card:GetHeight(), 80 + 4 * 68 + 20 + 44 + 24)
		falsy(f.rows[4].line:IsShown(), "no line under the last piece")
	end)

	-- The heights of the client's fonts are not known here: 20 points for a title of 16 and 17 for each line of 13 are a
	-- guess (1.25 and 1.3 of the size).
	it("holds five rows of two lines on the smallest screen, 768 points tall, at every interface size", function()
		local f = open()
		for _, row in ipairs(f.rows) do
			row.title.GetStringHeight = function() return 20 end
			row.text.GetStringHeight = function() return 2 * 17 end
		end
		local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
		UIParent:SetSize(1024, 768)
		for _, size in ipairs({ 80, 90, 100, 110, 120, 130 }) do
			A().Config:Set("account.settings.windowScale", size)
			W():OpenAll()
			A().Theme.Rescale()
			local height = f.card:GetHeight()
			eq(height, 80 + 5 * (20 + 2 + 34 + 18) + 20 + 44 + 24)
			truthy(math.abs(f:GetScale() - size / 100) < 0.011, "not made smaller at " .. size .. " %: " .. f:GetScale())
			truthy(height * f:GetScale() <= 768, size .. " %: " .. height * f:GetScale() .. " points of 768")
			truthy(f.card:GetWidth() * f:GetScale() <= 1024)
			local _, _, _, _, y = f.rows[5]:GetPoint(1)
			truthy(-y + f.rows[5]:GetHeight() + W().FOOT_GAP + W().FOOT + W().PAD <= height, "the fifth row is above the foot")
		end
		A().Config:Set("account.settings.windowScale", 100)
		UIParent:SetSize(uw, uh)
	end)

	it("follows the interface size, 80 % and 130 %, as a dialog does", function()
		local f = open()
		for _, size in ipairs({ 80, 130, 100 }) do
			A().Config:Set("account.settings.windowScale", size)
			A().Theme.Rescale()
			truthy(math.abs(f:GetScale() - size / 100) < 0.011, "the dialog follows " .. size .. " %, it is " .. f:GetScale())
			eq(f.card:GetWidth(), 640)
		end
	end)

	it("keeps every line of the nine languages in two lines of its row", function()
		local text = 484   -- the row's width less the badge and the open icon
		local function cjk(code) return code == "koKR" or code == "zhCN" end
		for _, code in ipairs({ "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN" }) do
			local tbl = {}
			local ns = { Locales = { Register = function(_, _, fn) fn(tbl) end } }
			local env = { LibStub = function() return { NewLocale = function() return tbl end } end }
			local chunk = assert(loadstring(Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua")))
			setfenv(chunk, env)
			chunk("AzerothAccord", ns)
			for _, release in ipairs(A().ReleaseNews.RELEASES) do
				for _, item in ipairs(release.items) do
					local n = 0
					for _ in tbl[item.text]:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
					local width = n * (cjk(code) and 13.5 or 7.5)   -- points at 13: a wide estimate for Latin and Cyrillic
					truthy(width <= 2 * text, code .. " " .. item.text .. ": " .. width .. " points")
					local t = 0
					for _ in tbl[item.title]:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t = t + 1 end
					truthy(t * (cjk(code) and 16 or 9) <= text, code .. " " .. item.title .. " is one line at 16 points")
				end
			end
		end
	end)
end)

describe("the logo behind the text", function()
	before_boot(member)

	local function open()
		updated("0.29.0")
		U():WhatsNew()
		return frame()
	end

	it("is the addon's own, a circle of 540 points at 10 %, clipped by the card, under every row, taking no click", function()
		local f = open()
		eq(f.logo:GetTexture(), A().Assets.logos.logo_news_256.path)
		eq(f.logo:GetWidth(), 540)
		eq(f.logo:GetHeight(), 540)
		eq(f.logo:GetAlpha(), 0.10)
		eq(W().LOGO_ALPHA, 0.10, "the same in the three themes")
		truthy(Mock.Look(f.clip).clipsChildren, "clipped by the card")
		falsy(f.clip:IsMouseEnabled(), "it takes no click")
		eq(f.logo:GetParent(), f.clip)
	end)

	-- The two pixels of the texture that give the worst contrast under a text (docs/specs/ui-style.md §9.20): the darkest
	-- and the brightest of the drawing that the circle shows whole. The texture is read from the file.
	local function pixels()
		local data = assert(Mock.ReadAddonFile("Media/logo_news_256.tga"), "the texture")
		local function u16(i) return data:byte(i) + data:byte(i + 1) * 256 end
		eq(data:byte(3), 2, "uncompressed true colour")
		eq(u16(13), 256); eq(u16(15), 256)
		eq(data:byte(17), 32, "32 bits")
		local base = 18 + data:byte(1)
		local dark, bright, darkL, brightL = nil, nil, 2, -1
		local edgeAlpha, centreAlpha
		for i = 0, 256 * 256 - 1 do
			local p = base + i * 4 + 1
			local b, g, r, a = data:byte(p, p + 3)
			if a == 255 then
				local lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
				if not dark or lum < darkL then dark, darkL = { r, g, b }, lum end
				if lum > brightL then bright, brightL = { r, g, b }, lum end
			end
			if i == 0 then edgeAlpha = a end
			if i == 128 * 256 + 128 then centreAlpha = a end
		end
		return dark, bright, edgeAlpha, centreAlpha
	end

	it("has the circle in its alpha channel: whole in the middle, nothing at the corners", function()
		local dark, bright, edge, centre = pixels()
		deepEq(dark, { 33, 13, 0 })
		deepEq(bright, { 255, 252, 148 })
		eq(edge, 0, "no square edge")
		eq(centre, 255)
	end)

	local function lum(c)
		local function f(v) v = v / 255 return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
		return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
	end
	local function ratio(a, b)
		local la, lb = lum(a), lum(b)
		if la < lb then la, lb = lb, la end
		return (la + 0.05) / (lb + 0.05)
	end
	local function rgb(token, theme)
		local r, g, b = A().Theme.Color(token, theme, "normal")
		return { r * 255, g * 255, b * 255 }
	end

	it("leaves the text its contrast, 4.5 to 1, in the three themes, over the darkest and the brightest pixel", function()
		local dark, bright = pixels()
		local a = W().LOGO_ALPHA
		for _, theme in ipairs({ "nebula", "aurora", "accord" }) do
			local surface = rgb("surface-3", theme)
			for _, token in ipairs({ "text-1", "text-2", "accent-text" }) do
				local ink = rgb(token, theme)
				for _, pixel in ipairs({ dark, bright }) do
					local under = {}
					for k = 1, 3 do under[k] = math.floor(a * pixel[k] + (1 - a) * surface[k] + 0.5) end
					local got = ratio(ink, under)
					truthy(got >= 4.5, theme .. " " .. token .. " over (" .. table.concat(pixel, ",") .. ") is " .. got)
				end
			end
		end
	end)

	it("uses no colour that carries a meaning, so the colour-vision modes change nothing in it", function()
		local source = Mock.ReadSource("AzerothAccord/UI/ReleaseNewsWindow.lua")
		for _, token in ipairs(A().Theme.VISION_TOKENS) do
			falsy(source:find('"' .. token .. '"', 1, true), "the window draws " .. token)
		end
		falsy(source:find("Cue", 1, true))
		falsy(source:find("VisionOn", 1, true), "Normal is the theme")
	end)
end)

describe("the card of the Info page", function()
	before_boot(member)

	local function info()
		truthy(Shell():OpenView("settings:info"))
		return A().SettingsView.frame.info
	end

	it("lists the title of each piece of the newest release with its icon, and the release", function()
		local i = info()
		eq(i.newsTitle:GetText(), L()["ABOUT_WHATSNEW"])
		eq(#i.news, 3)
		eq(i.news[1].label:GetText(), "The scan shows its progress")
		eq(i.news[2].label:GetText(), "Schedule opens on all events")
		eq(i.news[3].label:GetText(), "Raid is hidden, Search all is gone")
		eq(i.newsVersion:GetText(), "Version 1.0.4")
		for _, row in ipairs(i.news) do falsy(row.label:GetText():find("[%.]$"), "titles, not lines of words") end
	end)

	it("opens the window with the kept releases from a click on a row and from the icon, and names the icon", function()
		local i = info()
		falsy(shown())
		Mock.RunScript(i.news[1], "OnClick")
		truthy(shown())
		eq(#frame().releases, 3)
		esc()
		falsy(shown())
		Mock.RunScript(i.newsButton, "OnClick")
		truthy(shown())
		eq(tip(i.newsButton), "Show what is new")
		eq(#Mock.errors, 0)
	end)
end)
