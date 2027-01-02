-- Our side of the kit's mock client, part 2 (M43.3): the frames of the game that our code and tests ask for, and how our tests act on
-- a widget. What a widget was told is asked with Mock.Look(widget), of the kit.
local Mock, H = ...
local W = Mock.world
local ui = Mock.ui
local records = ui.records

-- The screen is 1920 x 1080 with an interface of 1080 points, the sizes our tests were written with. Another one lives through a
-- /reload (a test changes the scale between two sessions).
--   Mock.SetScreen(width, height, scale)   the size of UIParent in its own points, at this scale of the interface
W.screen = W.screen or { 1920, 1080, 768 / 1080 }
local setScreen = Mock.SetScreen
function Mock.SetScreen(width, height, scale)
	scale = scale or 1
	assert(math.abs(height * scale - 768) < 0.01, "Mock.SetScreen: the client's screen is 768 points high at scale 1")
	W.screen = { width, height, scale }
	setScreen(1080 * width / height, 1080, scale)
end
Mock.SetScreen(unpack(W.screen))

-- Files that the client does not have: path -> true.
Mock.missingTextures, Mock.missingFonts = ui.missing, ui.missing

-- Templates of the client that our code or our Guild window (85_communities.lua) names: here a plain frame of their type.
for name, kind in pairs({ PortraitFrameTemplate = "Frame", InsetFrameTemplate = "Frame", CommunitiesFrameTabTemplate = "CheckButton" }) do
	ui.templates[name] = { type = kind }
end

-- The chat frames: a line goes to Mock.output too, like that of print().
local frames = ui.types.ScrollingMessageFrame.kind.methods
local addMessage = frames.AddMessage
function frames.AddMessage(self, text, ...)
	addMessage(self, text, ...)
	W.output[#W.output + 1] = tostring(text)
end
DEFAULT_CHAT_FRAME = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
function GetNumChatWindows() return 1 end

WorldFrame = CreateFrame("Frame", "WorldFrame")
-- Blizzard's UI panel helpers (FrameXML UIParent.lua): an addon closes Blizzard's window with them, as its close button does.
function ShowUIPanel(f) if f and f.Show then f:Show() end end
function HideUIPanel(f) if f and f.Hide then f:Hide() end end

-- Scripts -----------------------------------------------------------------------------------------------------------------------
-- Runs a script of a widget and its hooks, as the client does: for a test that wants the script and not the gesture (Mock.Click,
-- Mock.Hover, Mock.Key of the kit ask that the player could do it).
Mock.RunScript = ui.run

-- A click is a hardware event: while its OnClick runs, Mock.hardware > 0 (protected calls, 68_lfglist.lua, 91_professions.lua).
local click = ui.click
function ui.click(...)
	Mock.hardware = (Mock.hardware or 0) + 1
	click(...)
	Mock.hardware = Mock.hardware - 1
end

-- The player writes `text` in place of what the box holds.
function Mock.TypeInto(edit, text)
	local record = records[edit]
	if text == "" then
		if record.text == "" then return end
		record.text, record.cursor = "x", 1
		ui.backspace(record)
	else
		record.text, record.cursor = "", 0
		ui.insert(record, text)
	end
end

-- Three questions that the client answers and the kit's v1.1.0 does not (asked of the kit, M43).
function ui.Frame.methods.GetResizeBounds(self)
	local b = ui.rec(self, "GetResizeBounds").bounds or {}
	return b[1] or 0, b[2] or 0, b[3] or 0, b[4] or 0
end
local texts = records[CreateFrame("Frame"):CreateFontString()].kind.methods
function texts.CanWordWrap(self) return ui.rec(self, "CanWordWrap").look.wordWrap ~= false end
function ui.kinds.Line.methods.GetThickness(self) return ui.rec(self, "GetThickness").look.thickness end   -- nil when nobody set it

-- The pointer, in points of UIParent. MoveCursor takes it there and runs the OnUpdate scripts once, as a frame would: what the player
-- drags follows it.
local function scale() return UIParent:GetEffectiveScale() end
Mock.cursor = setmetatable({}, {
	__index = function(_, axis) return ui.cursor[axis] / scale() end,
	__newindex = function(_, axis, value) ui.cursor[axis] = value * scale() end,
})
function Mock.MoveCursor(x, y)
	Mock.MoveMouse(x * scale(), y * scale())
	Mock.RunOnUpdate(0.016)
end
-- The kit's v1.0.0 divides the pointer by the scale although its rectangle is in points of the screen already, so at a scale that is
-- not 1 it misses what is under the pointer (asked of the kit, M43): the right answer here until its next version.
function ui.ScriptRegion.methods.IsMouseOver(self)
	ui.rec(self, "IsMouseOver")
	local left, bottom, width, height = ui.rect(self)
	if not left or not ui.visible(self) then return false end
	local x, y = ui.cursor.x, ui.cursor.y
	return x >= left and x <= left + width and y >= bottom and y <= bottom + height
end
-- The player presses the button on `region` at (x, y), drags along `path` ({ { x, y }, ... }) and lets go; opts.mouseDown: with the
-- scripts of the press and not those of a drag.
function Mock.DragAlong(region, x, y, path, opts)
	local first, last = "OnDragStart", "OnDragStop"
	if opts and opts.mouseDown then first, last = "OnMouseDown", "OnMouseUp" end
	Mock.cursor.x, Mock.cursor.y = x, y
	ui.run(region, first, "LeftButton")
	for _, p in ipairs(path) do Mock.MoveCursor(p[1], p[2]) end
	ui.run(region, last, "LeftButton")
end
-- The player drags `frame` to a point of the screen.
function Mock.Drag(frame, point, x, y)
	ui.run(frame, "OnDragStart", "LeftButton")
	frame:ClearAllPoints()
	frame:SetPoint(point or "CENTER", UIParent, point or "CENTER", x or 0, y or 0)
	ui.run(frame, "OnDragStop")
end

-- Slash commands ----------------------------------------------------------------------------------------------------------------
SlashCmdList = {}

-- Types a command in the chat box: Mock.Slash("/accord help"). Returns true when a handler ran.
function Mock.Slash(line)
	local command, rest = line:match("^(/%S+)%s*(.*)$")
	if not command then error("Mock.Slash: expected a line starting with '/', got " .. tostring(line), 2) end
	command = command:lower()
	for key, handler in pairs(SlashCmdList) do
		local i = 1
		while rawget(_G, "SLASH_" .. key .. i) do
			if rawget(_G, "SLASH_" .. key .. i):lower() == command then
				Mock.safecall(handler, rest, DEFAULT_CHAT_FRAME)
				return true
			end
			i = i + 1
		end
	end
	return false
end

-- The tooltip of the game -------------------------------------------------------------------------------------------------------
-- It has no script for an item or a unit (W19 of the kit's facts): who adds lines asks TooltipDataProcessor, whose functions run after
-- the game's own lines, with what the tooltip shows. What the game's lines say is not imitated.
Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2 }
local postCalls = {}
TooltipDataProcessor = {
	AddTooltipPostCall = function(kind, fn)
		postCalls[kind] = postCalls[kind] or {}
		table.insert(postCalls[kind], fn)
	end,
}
function ui.tooltipData(tooltip, field, value)
	if field == "link" then
		value = tonumber(value:match("item:(%d+)"))
		field = value and "item"
	end
	if field ~= "item" then return end
	for _, fn in ipairs(postCalls[Enum.TooltipDataType.Item] or {}) do Mock.safecall(fn, tooltip, { type = Enum.TooltipDataType.Item, id = value }) end
end

-- The lines of GameTooltip, as texts; the two halves of a double line with a space between.
function Mock.TipLines()
	local lines = {}
	for i, line in ipairs(Mock.Look(GameTooltip).lines) do lines[i] = line.left .. (line.right and " " .. line.right or "") end
	return lines
end
-- The tooltip of an item, as the game opens it over a bag. Returns its lines.
function Mock.ShowItemTooltip(id)
	GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	GameTooltip:SetItemByID(id)
	GameTooltip:Show()
	return Mock.TipLines()
end
