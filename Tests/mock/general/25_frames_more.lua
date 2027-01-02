-- Mock client, part 3b (Accord, M1.8): the frame methods of movable, resizable and scrolling windows and multi-line
-- edit boxes, added to the generic widget of Tests/mock/20_frames.lua.
--
-- Imitates (dump: ../WoW-Addons/docs/api/UI-Widgets-Frames/): SetMovable, IsMovable, RegisterForDrag, StartMoving,
-- StopMovingOrSizing, SetClampedToScreen, SetResizable, IsResizable, SetResizeBounds, StartSizing, SetToplevel, Raise,
-- SetMultiLine, IsMultiLine, SetTextInsets, SetMaxLetters, SetScrollChild, GetScrollChild, SetVerticalScroll,
-- GetVerticalScroll, GetVerticalScrollRange, SetJustifyV, SetWordWrap, SetNonSpaceWrap, RegisterForClicks, SetMotionScriptsWhileDisabled.
-- Moving and sizing are instant: StartMoving records that the frame is being moved; StopMovingOrSizing keeps the point
-- a test set with SetPoint in between (Mock.Drag does both), and fires nothing.
local Mock, H = ...

local Widget = getmetatable(UIParent).__index

function Widget:SetMovable(v) self._movable = v and true or false end
function Widget:IsMovable() return self._movable == true end
function Widget:RegisterForDrag(...) self._drag = { ... } end
function Widget:StartMoving() self._moving = true end
function Widget:StopMovingOrSizing() self._moving, self._sizing = false, false end
function Widget:SetClampedToScreen(v) self._clamped = v and true or false end
-- true while a test says the pointer is on the widget (widget._mouseOver = true)
function Widget:IsMouseOver() return self._mouseOver == true end
function Widget:SetResizable(v) self._resizable = v and true or false end
function Widget:IsResizable() return self._resizable == true end
function Widget:SetResizeBounds(minW, minH, maxW, maxH) self._bounds = { minW, minH, maxW, maxH } end
function Widget:StartSizing() self._sizing = true end
function Widget:SetToplevel(v) self._toplevel = v and true or false end
function Widget:Raise() self._raised = (self._raised or 0) + 1 end
function Widget:SetMultiLine(v) self._multiLine = v and true or false end
function Widget:IsMultiLine() return self._multiLine == true end
function Widget:SetTextInsets() end
function Widget:SetMaxLetters(n) self._maxLetters = n end
function Widget:SetScrollChild(child) self._scrollChild = child end
function Widget:GetScrollChild() return self._scrollChild end
function Widget:SetVerticalScroll(v) self._vscroll = v end
function Widget:GetVerticalScroll() return self._vscroll or 0 end
function Widget:GetVerticalScrollRange() return 0 end
function Widget:SetJustifyV(v) self._justifyV = v end
function Widget:SetWordWrap(v) self._wordWrap = v end
function Widget:CanWordWrap() return self._wordWrap ~= false end   -- the client wraps by default
function Widget:SetNonSpaceWrap(v) self._nonSpaceWrap = v end
function Widget:RegisterForClicks(...) self._clicks = { ... } end
function Widget:SetMotionScriptsWhileDisabled(v) self._motionDisabled = v end

-- Geometry and the pointer (fix of 2026-11-29, the window that stuck to the screen edges). Off by default: a test turns
-- it on with Mock.SetScreen(width, height, scale), the size of UIParent in UI units and the UI scale; that screen is
-- part of Mock.world, so it survives Mock.Reload() (a test changes the scale between two sessions). Then a frame anchored by ONE point to UIParent has a
-- real rectangle (GetLeft, GetRight, GetTop, GetBottom, GetCenter, GetRect, in UIParent's units: the mock frames have
-- scale 1), GetCursorPosition answers Mock.cursor (screen pixels: UI units times UIParent:GetEffectiveScale()), and
-- StartMoving / StartSizing behave as the client does: the frame follows the pointer with the offset it was grabbed at
-- and, when clamped to the screen, is held inside it (dump: ScriptRegionResizing / FrameAPI StartMoving,
-- SetClampedToScreen; UI-Systems-Input GetCursorPosition). Mock.MoveCursor(x, y) moves the pointer in UI units and runs
-- the OnUpdate scripts once, as a frame of the game would.
local W = Mock.world
function Mock.SetScreen(width, height, scale)
	W.screen = { width, height, scale or 1 }
	UIParent._width, UIParent._height, UIParent._scale = width, height, scale or 1
end
if W.screen then UIParent._width, UIParent._height, UIParent._scale = W.screen[1], W.screen[2], W.screen[3] end
Mock.cursor = { x = 0, y = 0 }
function GetCursorPosition()
	local s = UIParent:GetEffectiveScale() or 1
	return Mock.cursor.x * s, Mock.cursor.y * s
end

local function along(point, w, h)   -- the offset of `point` from the bottom-left corner of a w x h rectangle
	point = point or "CENTER"
	local x = point:find("LEFT") and 0 or point:find("RIGHT") and w or w / 2
	local y = point:find("BOTTOM") and 0 or point:find("TOP") and h or h / 2
	return x, y
end
Mock.PointOffset = along

local function rect(self)   -- left, bottom, width, height, or nil when the mock cannot tell
	if not W.screen then return nil end
	if self == UIParent then return 0, 0, self._width, self._height end
	local p = self._points[1]
	if #self._points ~= 1 or p[2] ~= UIParent or type(self._width) ~= "number" or type(self._height) ~= "number" then return nil end
	local rx, ry = along(p[3], UIParent._width, UIParent._height)
	local ox, oy = along(p[1], self._width, self._height)
	return rx + p[4] - ox, ry + p[5] - oy, self._width, self._height
end
Mock.Rect = rect

local plain = { GetCenter = Widget.GetCenter, GetLeft = Widget.GetLeft, GetRight = Widget.GetRight, GetTop = Widget.GetTop,
	GetBottom = Widget.GetBottom, GetRect = Widget.GetRect }
function Widget:GetCenter()
	local l, b, w, h = rect(self)
	if l then return l + w / 2, b + h / 2 end
	return plain.GetCenter(self)
end
function Widget:GetLeft() local l = rect(self) if l then return l end return plain.GetLeft(self) end
function Widget:GetBottom() local _, b = rect(self) if b then return b end return plain.GetBottom(self) end
function Widget:GetRight() local l, _, w = rect(self) if l then return l + w end return plain.GetRight(self) end
function Widget:GetTop() local _, b, _, h = rect(self) if b then return b + h end return plain.GetTop(self) end
-- With a screen set, the effective scale is the product of the scales up to UIParent, as in the client.
local plainEffectiveScale = Widget.GetEffectiveScale
function Widget:GetEffectiveScale()
	if not W.screen then return plainEffectiveScale(self) end
	local s, f = 1, self
	while f do s, f = s * (f._scale or 1), f._parent end
	return s
end
function Widget:GetRect()
	local l, b, w, h = rect(self)
	if l then return l, b, w, h end
	return plain.GetRect(self)
end

-- The client while a frame is moved: bottom-left = pointer - grab offset, then pushed back inside the screen when the
-- frame is clamped. The grab offset never changes, so a frame pushed against an edge stays there until the pointer comes
-- back to where it grabbed it. Re-anchored BOTTOMLEFT to UIParent, as the client does while it moves a frame.
local function followPointer(self)
	local m = self._move
	local l, b = Mock.cursor.x - m.dx, Mock.cursor.y - m.dy
	if self._clamped then
		l = math.max(0, math.min(l, UIParent._width - self._width))
		b = math.max(0, math.min(b, UIParent._height - self._height))
		if self._width > UIParent._width then l = 0 end
		if self._height > UIParent._height then b = UIParent._height - self._height end
	end
	self._points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b } }
end

local plainStartMoving, plainStartSizing, plainStop = Widget.StartMoving, Widget.StartSizing, Widget.StopMovingOrSizing
function Widget:StartMoving()
	plainStartMoving(self)
	local l, b = rect(self)
	if l then self._move = { dx = Mock.cursor.x - l, dy = Mock.cursor.y - b } end
end
function Widget:StartSizing(point)
	plainStartSizing(self)
	local l, b, w, h = rect(self)
	if l then self._size = { point = point or "BOTTOMRIGHT", l = l, top = b + h, w = w, h = h, x = Mock.cursor.x, y = Mock.cursor.y } end
end
function Widget:StopMovingOrSizing()
	plainStop(self)
	self._move, self._size = nil, nil
end

-- The client while a frame is sized from its bottom-right corner: the top-left stays, the size follows the pointer
-- inside the resize bounds (re-anchored TOPLEFT to UIParent).
local function followSizing(self)
	local s = self._size
	local w, h = s.w + (Mock.cursor.x - s.x), s.h - (Mock.cursor.y - s.y)
	local bounds = self._bounds or {}
	w = math.max(bounds[1] or 1, math.min(w, bounds[3] or math.huge))
	h = math.max(bounds[2] or 1, math.min(h, bounds[4] or math.huge))
	self._width, self._height = w, h
	self._points = { { "TOPLEFT", UIParent, "BOTTOMLEFT", s.l, s.top } }
end

function Mock.MoveCursor(x, y)
	Mock.cursor.x, Mock.cursor.y = x, y
	for _, f in ipairs(Mock.frames) do
		if f._moving and f._move then followPointer(f) end
		if f._sizing and f._size then followSizing(f) end
	end
	Mock.RunOnUpdate(0.016)
end

-- The player presses the button on `region` at (x, y), drags along `path` ({ {x, y}, ... }, UI units) and lets go:
-- OnMouseDown / OnDragStart, the pointer moves, OnDragStop / OnMouseUp, as the client fires them.
function Mock.DragAlong(region, x, y, path, opts)
	Mock.cursor.x, Mock.cursor.y = x, y
	if opts and opts.mouseDown then Mock.RunScript(region, "OnMouseDown", "LeftButton")
	else Mock.RunScript(region, "OnDragStart", "LeftButton") end
	for _, p in ipairs(path) do Mock.MoveCursor(p[1], p[2]) end
	if opts and opts.mouseDown then Mock.RunScript(region, "OnMouseUp", "LeftButton")
	else Mock.RunScript(region, "OnDragStop") end
end

-- The player drags `frame` to a point: OnDragStart, the new point, OnDragStop (the scripts the window installed).
function Mock.Drag(frame, point, x, y)
	Mock.RunScript(frame, "OnDragStart", "LeftButton")
	frame:ClearAllPoints()
	frame:SetPoint(point or "CENTER", UIParent, point or "CENTER", x or 0, y or 0)
	Mock.RunScript(frame, "OnDragStop")
end

-- Show and Hide run the OnShow / OnHide script AND the functions added with HookScript, as the client does (the generic
-- widget ran only the script). A frame that becomes visible or hidden because its parent did also runs its own OnShow /
-- OnHide, children that are themselves shown only (M2.3).
local function cascade(widget, script)
	for _, child in ipairs(widget._children) do
		if child._shown then
			Mock.RunScript(child, script)
			cascade(child, script)
		end
	end
end
function Widget:Show()
	if not self._shown then
		self._shown = true
		Mock.RunScript(self, "OnShow")
		cascade(self, "OnShow")
	end
end
function Widget:Hide()
	if self._shown then
		self._shown = false
		Mock.RunScript(self, "OnHide")
		cascade(self, "OnHide")
	end
end

-- SimpleHTML (dump: UI-Widgets-Frames/SimpleHTMLAPI, SimpleFrameAPI), M11.3: a font and a colour per kind of text,
-- hyperlinks, and the height of the content. GetContentHeight answers Mock.htmlHeight (nil: 0, as before a layout).
local setFontObject, setTextColor = Widget.SetFontObject, Widget.SetTextColor
function Widget:SetFontObject(a, b)
	if self._type ~= "SimpleHTML" or b == nil then return setFontObject(self, a) end
	self._fonts = self._fonts or {}
	self._fonts[a] = b
end
function Widget:SetTextColor(a, ...)
	if self._type ~= "SimpleHTML" or type(a) ~= "string" then return setTextColor(self, a, ...) end
	self._colors = self._colors or {}
	self._colors[a] = { ... }
end
function Widget:SetHyperlinksEnabled(v) self._hyperlinks = v and true or false end
function Widget:GetContentHeight() return Mock.htmlHeight and Mock.htmlHeight(self) or 0 end

-- The one question of the kit's mock that the tests still on ours ask too (M43.4): a test file has tests on both, and what they read
-- about a widget is written once. Only what those tests ask.
function Mock.Look(widget) return { wordWrap = widget._wordWrap, nonSpaceWrap = widget._nonSpaceWrap } end
