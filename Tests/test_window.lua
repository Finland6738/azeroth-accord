-- The Accord window near the screen edges (fix of 2026-11-29; SPEC-04 §3, docs/specs/ui-style.md §3). The owner found it
-- "sticky" in game: pushed against an edge it stayed there, and it was hard to put back. These tests run on the mock's
-- geometry (Mock.SetScreen, Tests/mock/20_kit_widgets.lua): UIParent is 1366 x 768 at UI scale 1 (a 1920 x 1080 screen),
-- the pointer moves with Mock.MoveCursor and the client's StartMoving / StartSizing are imitated, clamping included.
local function A() return AzerothAccord end
local function Win() return A().Window end
local function Card() return A().MemberCard end
local SW, SH = 1366, 768

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Ann", level = 60, class = "PRIEST", rank = 1, guid = "Player-1-00000A01" },
		{ name = "Bob", level = 50, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
	} }
end

local function onScreen(f, note)
	local s = f:GetScale()   -- the client gives the rectangle in the frame's own points
	local l, b, w, h = f:GetRect()
	l, b, w, h = l * s, b * s, w * s, h * s
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	truthy(l >= -0.01 and b >= -0.01 and l + w <= sw + 0.01 and b + h <= sh + 0.01,
		string.format("%s: %.1f, %.1f, %.1f x %.1f on a %.1f x %.1f screen", note or "on the screen", l, b, w, h, sw, sh))
end

-- a point of the title bar (the top 52 units of the window)
local function grabBar(f)
	local l, b, w, h = f:GetRect()
	return l + w / 2, b + h - 20
end

local function startDrag(f, x, y)
	Mock.cursor.x, Mock.cursor.y = x, y
	Mock.RunScript(f.titleBar, "OnDragStart", "LeftButton")
end
local function stopDrag(f) Mock.RunScript(f.titleBar, "OnDragStop") end

describe("the targets of the window (usability pass, 2026-11-30)", function()
	before_boot(function(M) guild() M.SetScreen(SW, SH, 1) end)

	it("the resize grip answers on at least 24 points around its mark", function()
		Mock.Slash("/accord")
		local grip = Win().frame.grip
		truthy(grip:GetWidth() >= 24 and grip:GetHeight() >= 24)
		eq(grip.icon:GetWidth(), 14)
	end)
end)

describe("the size of the interface (usability pass, 2026-11-30)", function()
	before_boot(function(M) guild() M.SetScreen(SW, SH, 1) end)

	it("draws the window at the chosen size, on the screen, and keeps it across a reopen", function()
		Mock.Slash("/accord")
		local f = Win().frame
		eq(f:GetScale(), 1)
		truthy(A().SettingsModel.SetLook("windowScale", 120))
		eq(f:GetScale(), 1.2)
		onScreen(f, "at 120%")
		Win():Close()
		Mock.Slash("/accord")
		eq(f:GetScale(), 1.2)
		onScreen(f, "reopened")
		truthy(A().SettingsModel.SetLook("windowScale", 80))
		eq(f:GetScale(), 0.8)
		onScreen(f, "at 80%")
		falsy(A().SettingsModel.SetLook("windowScale", 300), "not one of the sizes")
		eq(f:GetScale(), 0.8)
	end)
end)

describe("the Accord window near the screen edges (fix 2026-11-29)", function()
	before_boot(function(M) guild() M.SetScreen(SW, SH, 1) end)

	it("opens inside the screen: the default shrinks to fit a 1366 x 768 screen", function()
		Mock.Slash("/accord")
		local f = Win().frame
		eq(f:GetWidth(), SW - 40); eq(f:GetHeight(), SH - 80)
		onScreen(f)
	end)

	it("pushed past the left edge, it follows the pointer back at once: it never sticks there", function()
		A().Config:Set("char.ui.windowSize", { w = 900, h = 600, v = Win().SIZE_VERSION })
		Mock.Slash("/accord")
		local f = Win().frame
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x - 300, y)
		eq(f:GetLeft(), 0, "it touches the edge")
		Mock.MoveCursor(x - 600, y)
		eq(f:GetLeft(), 0, "and stays on the screen")
		Mock.MoveCursor(x - 550, y)
		near(f:GetLeft(), 50, 0.01, "50 units back as soon as the pointer comes back 50")
		stopDrag(f)
		near(f:GetLeft(), 50, 0.01, "no jump when the button is released")
		onScreen(f)
	end)

	it("touches each edge and comes back from it at once", function()
		Mock.Slash("/accord")
		local f = Win().frame
		local edges = {
			{ "left", -400, 0, function() return f:GetLeft() end, 0, 30 },
			{ "right", 400, 0, function() return f:GetRight() end, SW, SW - 30 },
			{ "top", 0, 300, function() return f:GetTop() end, SH, SH - 30 },
			{ "bottom", 0, -300, function() return f:GetBottom() end, 0, 30 },
		}
		for _, e in ipairs(edges) do
			local name, dx, dy, edge, at, back = e[1], e[2], e[3], e[4], e[5], e[6]
			local x, y = grabBar(f)
			startDrag(f, x, y)
			Mock.MoveCursor(x + dx / 2, y + dy / 2)
			Mock.MoveCursor(x + dx, y + dy)
			near(edge(), at, 0.01, name .. ": it touches the edge")
			local sx, sy = dx == 0 and 0 or (dx > 0 and -30 or 30), dy == 0 and 0 or (dy > 0 and -30 or 30)
			Mock.MoveCursor(x + dx + sx, y + dy + sy)
			near(edge(), back, 0.01, name .. ": 30 back with the pointer")
			stopDrag(f)
			onScreen(f, name)
			-- and back to the middle
			x, y = grabBar(f)
			local cx, cy = f:GetCenter()
			startDrag(f, x, y)
			Mock.MoveCursor(x + (SW / 2 - cx), y + (SH / 2 - cy))
			stopDrag(f)
			local mx, my = f:GetCenter()
			near(mx, SW / 2, 0.01, name .. ": back in the middle"); near(my, SH / 2, 0.01)
		end
	end)

	it("the free spots of the window move it the same way, and the place is saved from the centre", function()
		Mock.Slash("/accord")
		local f = Win().frame
		local l, b = f:GetRect()
		Mock.cursor.x, Mock.cursor.y = l + 100, b + 100
		Mock.RunScript(f, "OnDragStart", "LeftButton")
		Mock.MoveCursor(l + 90, b + 90)
		Mock.RunScript(f, "OnDragStop")
		near(f:GetLeft(), l - 10, 0.01)
		local pos = A().Config:Get("char.ui.windowPos")
		eq(pos.point, "CENTER"); eq(pos.relPoint, "CENTER"); eq(pos.v, Win().POS_VERSION)
		near(pos.x, -10, 0.01); near(pos.y, -10, 0.01)
		local point, rel, relPoint = f:GetPoint(1)
		eq(point, "CENTER"); eq(rel, UIParent); eq(relPoint, "CENTER")
	end)

	it("keeps its place across a reload, and stays on the screen when the UI scale changes", function()
		Mock.Slash("/accord")
		local f = Win().frame
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x + 12, y - 25)
		stopDrag(f)
		local cx, cy = f:GetCenter()
		Mock.Reload()
		Mock.Slash("/accord")
		local nx, ny = Win().frame:GetCenter()
		near(nx, cx, 0.01, "the same place after /reload"); near(ny, cy, 0.01)
		-- a smaller UI scale: UIParent grows; the window keeps its offset from the centre
		Mock.SetScreen(SW / 0.75, SH / 0.75, 0.75)
		Mock.Reload()
		Mock.Slash("/accord")
		f = Win().frame
		local px, py = f:GetCenter()
		near(px - UIParent:GetWidth() / 2, cx - SW / 2, 0.01); near(py - UIParent:GetHeight() / 2, cy - SH / 2, 0.01)
		onScreen(f, "at scale 0.75")
		-- into the top right corner there, then back to scale 1
		x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x + 2000, y + 2000)
		stopDrag(f)
		near(f:GetRight(), UIParent:GetWidth(), 0.01); near(f:GetTop(), UIParent:GetHeight(), 0.01)
		Mock.SetScreen(SW, SH, 1)
		Mock.Reload()
		Mock.Slash("/accord")
		onScreen(Win().frame, "back at scale 1")
		near(Win().frame:GetRight(), SW, 0.01, "in the same corner"); near(Win().frame:GetTop(), SH, 0.01)
	end)

	it("a size saved larger than the screen shrinks to fit it", function()
		A().Config:Set("char.ui.windowSize", { w = 1600, h = 1000, v = Win().SIZE_VERSION })
		A().Config:Set("char.ui.windowPos", { point = "CENTER", relPoint = "CENTER", x = 400, y = 300, v = Win().POS_VERSION })
		Mock.Slash("/accord")
		local f = Win().frame
		eq(f:GetWidth(), SW); eq(f:GetHeight(), SH)
		onScreen(f)
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x + 100, y - 100)
		stopDrag(f)
		onScreen(f, "it does not jump when dragged")
		eq(A().Config:Get("char.ui.windowSize").w, SW, "the size that fits is saved")
	end)

	it("a broken saved place is moved once into the screen and saved from the centre", function()
		A().Config:Set("char.ui.windowPos", { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 3000, y = -500 })
		Mock.Slash("/accord")
		local f = Win().frame
		onScreen(f)
		local pos = A().Config:Get("char.ui.windowPos")
		eq(pos.point, "CENTER"); eq(pos.v, Win().POS_VERSION)
		near(f:GetRight(), SW, 0.01, "against the right edge, where it was"); near(f:GetBottom(), 0, 0.01)
	end)

	it("a place saved by an older version keeps the same spot", function()
		A().Config:Set("char.ui.windowSize", { w = 900, h = 600, v = Win().SIZE_VERSION })
		A().Config:Set("char.ui.windowPos", { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 10, y = 700 })
		Mock.Slash("/accord")
		local f = Win().frame
		near(f:GetLeft(), 10, 0.01); near(f:GetTop(), 700, 0.01)
		eq(A().Config:Get("char.ui.windowPos").point, "CENTER", "migrated")
	end)

	it("the grip never makes it larger than the screen, and it stays inside", function()
		A().Config:Set("char.ui.windowSize", { w = 900, h = 600, v = Win().SIZE_VERSION })
		Mock.Slash("/accord")
		local f = Win().frame
		local _, b, w = f:GetRect()
		local l = f:GetLeft()
		Mock.DragAlong(f.grip, l + w - 5, b + 5, { { l + w + 300, b - 300 }, { l + w + 900, b - 900 } }, { mouseDown = true })
		truthy(f:GetWidth() <= SW and f:GetHeight() <= SH, "no larger than the screen")
		onScreen(f)
		near(f:GetLeft(), l, 0.01, "the top left corner stays")
		local size = A().Config:Get("char.ui.windowSize")
		eq(size.w, f:GetWidth()); eq(size.h, f:GetHeight())
	end)

	it("with the member card open, it moves freely and the card goes to the side with room", function()
		Mock.SetScreen(SW / 0.75, SH / 0.75, 0.75)
		A().Config:Set("char.ui.windowSize", { w = 900, h = 600, v = Win().SIZE_VERSION })
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		truthy(Card().ShowGUID and Card():ShowGUID("Player-1-00000B0B"), "the card opens")
		truthy(Card().detached, "beside the window")
		local _, rel, relPoint = Card().frame:GetPoint(1)
		eq(rel, Win().frame); eq(relPoint, "TOPRIGHT", "on the right at first")
		local f = Win().frame
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x + 2000, y)
		near(f:GetRight(), UIParent:GetWidth(), 0.01, "the window reaches the right edge: the card does not hold it")
		Mock.MoveCursor(x + 1900, y)
		near(f:GetRight(), UIParent:GetWidth() - 100, 0.01, "and comes back at once")
		stopDrag(f)
		local point, rel2, relPoint2 = Card().frame:GetPoint(1)
		eq(point, "TOPRIGHT"); eq(rel2, f); eq(relPoint2, "TOPLEFT", "the card moved to the left, where there is room")
		truthy(Card():IsShown())
		onScreen(f)
	end)

	it("with no room on either side of a wide window, the card stands over its right edge, on the screen", function()
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		truthy(Card():ShowGUID("Player-1-00000B0B"))
		local point, rel, relPoint = Card().frame:GetPoint(1)
		eq(point, "TOPRIGHT"); eq(rel, Win().frame); eq(relPoint, "TOPRIGHT")
		eq(Card().frame:GetWidth(), Card().WIDTH)
	end)

	it("/accord resetwindow puts it back to the default size in the middle of the screen", function()
		A().Config:Set("char.ui.windowSize", { w = 900, h = 600, v = Win().SIZE_VERSION })
		Mock.Slash("/accord")
		local f = Win().frame
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x - 500, y + 200)
		stopDrag(f)
		Mock.Slash("/accord resetwindow")
		isNil(AzerothAccordCharDB.ui.windowPos); isNil(AzerothAccordCharDB.ui.windowSize)
		eq(f:GetWidth(), SW - 40); eq(f:GetHeight(), SH - 80)
		local cx, cy = f:GetCenter()
		near(cx, SW / 2, 0.01); near(cy, SH / 2, 0.01)
		contains(table.concat(Mock.PlainOutput(), "\n"), "default size")
	end)

	it("hidden in the middle of a drag, it stops moving", function()
		Mock.Slash("/accord")
		local f = Win().frame
		local x, y = grabBar(f)
		startDrag(f, x, y)
		Mock.MoveCursor(x - 10, y)
		Win():Close()
		local l = f:GetLeft()
		Mock.MoveCursor(x - 200, y)
		eq(f:GetLeft(), l, "the window no longer follows the pointer")
		Win():Open()
		Mock.MoveCursor(x - 300, y)
		eq(f:GetLeft(), l)
	end)
end)
