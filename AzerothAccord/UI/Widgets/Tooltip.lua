-- Widget kit, part 5: the addon's own Tooltip (docs/specs/ui-style.md §3, §9.6): one frame for the whole addon, in ONE
-- form (#391, owner 2026-12-02; it replaces the two forms of M12.7): a dark elevated surface (surface-3), radius 8, a
-- 1 px `border` ring and a soft shadow, 12 points of padding, at most 280 wide. The first of several lines is the title
-- (medium weight, text-1: never the orange of the actions), unless the content says title = false (the whole texts of
-- a table's cut cells, all alike); the other lines are text-1, a secondary line (token text-3 or text-2) text-2. A line
-- of a kind (token ok, warn or err) keeps its text in text-1 and gets the kind's icon in the kind's colour at its left:
-- the meaning is never told by colour alone. The accent tokens are read as text-1 (a tooltip is not an action).
-- It shows lines the caller already translated.
-- The addon's tooltip follows the interface size (Theme.ScalePopup, #457). GameTooltip never does: it is one frame for
-- the game and every addon, a scale set on it would stay on their tooltips, and its lines cannot be sized apart.
-- The game's GameTooltip is used for ITEMS and SPELLS only, through Tooltip.Item and Tooltip.Spell (the comparison, the
-- link, the spell's text come from the game), never called by a view (Tests/test_widgets.lua checks it); the lines the
-- addon adds to it are in the game's own colours (Theme.GameColor). Core/Init.lua's addon-menu button keeps the game's
-- tooltip, which that API needs.
-- M6.11, new in Azeroth Accord (FDCP only describes it). Lua 5.1; one unprotected frame made on first use.
--   Widgets.Tooltip.Show(owner, content, anchor)   content: "text" | { "title", "line", { text = "...", token = "ok" } ...,
--                                                  title = false? }
--   Widgets.Tooltip.Hide()
--   Widgets.Tooltip.Attach(frame, source, anchor)  source: content | function(owner) -> content (nil shows nothing)
--   Widgets.Tooltip.Item(owner, link, anchor, extra) / Widgets.Tooltip.Spell(owner, spell, anchor, extra) /
--   Widgets.Tooltip.HideItem() / Widgets.Tooltip.AttachItem(frame, function(owner) -> link)
-- anchor: "BOTTOM" (default, under the owner), "TOP", "RIGHT", "LEFT", or a point { point, relativeTo, relativePoint, x, y }
-- (2026-11-27: a recipe's tooltip next to its name, not at the far end of the row).
local ADDON_NAME, ns = ...
ns = ns or {}
local Widgets, Theme = ns.Widgets, ns.Theme
local type, ipairs, tostring, max, min = type, ipairs, tostring, math.max, math.min

local Tooltip = {}
Widgets.Tooltip = Tooltip

Tooltip.MAX_WIDTH, Tooltip.MAX_LINES = 280, 16
-- the one form: padding, the room under a title, between two lines, the smallest height, the icon of a line's kind
Tooltip.BOX = { pad = 12, titleGap = 6, lineGap = 4, minHeight = 32, icon = 14, iconGap = 6, radius = "small" }
-- the icon of a line's kind (Widgets.TONE_ICONS: check_circle, warning, error)
Tooltip.KINDS = { ok = true, warn = true, err = true }
-- how a line's token is drawn in the tooltip: a secondary line in text-2 (never text-3, under 4.5:1 on some surfaces),
-- the accent as plain text
local INK = { ["text-3"] = "text-2", ["text-2"] = "text-2", accent = "text-1", ["accent-text"] = "text-1",
	ok = "text-1", warn = "text-1", err = "text-1" }
local OFFSET = 6

local frame   -- made on first use

local function build()
	local f = CreateFrame("Frame", "AzerothAccordTooltip", UIParent)
	f:SetFrameStrata("TOOLTIP")
	f:SetClampedToScreen(true)
	f:EnableMouse(false)   -- it never takes a click: the pointer goes through to what is under it
	f.parts = Theme.Panel(f, { radius = Tooltip.BOX.radius, fill = "surface-3", border = "border", shadow = true })
	f.lines, f.marks = {}, {}
	f:Hide()
	Theme.ScalePopup(f)
	return f
end

local function line(f, i)
	local fs = f.lines[i]
	if not fs then
		fs = Theme.NewText(f, "Body", "text-1")
		fs:SetJustifyH("LEFT")
		if fs.SetWordWrap then fs:SetWordWrap(true) end
		f.lines[i] = fs
	end
	return fs
end

local function mark(f, i)
	local m = f.marks[i]
	if not m then
		m = Widgets.Icon(f, "check_circle", Tooltip.BOX.icon, "ok", "OVERLAY")
		f.marks[i] = m
	end
	return m
end

local function normalise(content)
	local list = {}
	if type(content) == "table" and content.text == nil then
		for i = 1, min(#content, Tooltip.MAX_LINES) do list[i] = content[i] end
	elseif content ~= nil then
		list[1] = content
	end
	return list
end

local function textOf(entry) return type(entry) == "table" and tostring(entry.text or "") or tostring(entry) end
local function tokenOf(entry) return type(entry) == "table" and entry.token or nil end

-- A point anchor's offsets are measured in the owner's units (a name's width); `tip` reads them in its own.
local function pointFor(tip, owner, anchor)
	local mine = owner and owner.GetEffectiveScale and owner:GetEffectiveScale()
	local theirs = tip.GetEffectiveScale and tip:GetEffectiveScale()
	local k = (mine and theirs and mine > 0 and theirs > 0) and mine / theirs or 1
	return anchor[1], anchor[2], anchor[3], (anchor[4] or 0) * k, (anchor[5] or 0) * k
end

-- Shows `content` next to `owner`. Returns the frame, or nil when there is nothing to show.
function Tooltip.Show(owner, content, anchor)
	local list = normalise(content)
	if #list == 0 then Tooltip.Hide(); return nil end
	frame = frame or build()
	local f, B = frame, Tooltip.BOX
	local titled = #list > 1 and not (type(content) == "table" and content.title == false)
	f.titled = titled
	local widest = 0
	for i, entry in ipairs(list) do
		local fs = line(f, i)
		local title = titled and i == 1
		local token = tokenOf(entry)
		local kind = not title and token ~= nil and Tooltip.KINDS[token] == true
		fs:SetFontObject(Theme.Font(title and "BodyMedium" or "Body"))
		fs:SetWidth(0)   -- natural width first
		fs:SetText(textOf(entry))
		Theme.Text(fs, title and "text-1" or (token and (INK[token] or token)) or "text-1")
		fs.kind = kind and token or nil
		local m = f.marks[i]
		if kind then
			m = mark(f, i)
			ns.Assets.SetIcon(m, Widgets.TONE_ICONS[token], true)
			Theme.Tint(m, token)
		end
		if m then m:SetShown(kind) end
		widest = max(widest, (fs:GetStringWidth() or 0) + (kind and (B.icon + B.iconGap) or 0))
	end
	for i = #list + 1, #f.lines do
		f.lines[i]:SetText(""); f.lines[i]:Hide()
		if f.marks[i] then f.marks[i]:Hide() end
	end
	local width = min(max(widest, 24), Tooltip.MAX_WIDTH)
	local y = B.pad
	for i = 1, #list do
		local fs = f.lines[i]
		if i > 1 then y = y + ((titled and i == 2) and B.titleGap or B.lineGap) end
		local indent = fs.kind and (B.icon + B.iconGap) or 0
		fs:ClearAllPoints()
		fs:SetWidth(width - indent)
		fs:SetPoint("TOPLEFT", f, "TOPLEFT", B.pad + indent, -y)
		fs:Show()
		if fs.kind then
			local m = f.marks[i]
			m:ClearAllPoints()
			m:SetPoint("TOPLEFT", f, "TOPLEFT", B.pad, -y)
		end
		y = y + (fs:GetStringHeight() or 14)
	end
	f:SetSize(width + B.pad * 2, max(B.minHeight, y + B.pad))
	f.owner = owner
	f:ClearAllPoints()
	anchor = anchor or "BOTTOM"
	if type(anchor) == "table" then f:SetPoint(pointFor(f, owner, anchor))
	elseif anchor == "TOP" then f:SetPoint("BOTTOM", owner, "TOP", 0, OFFSET)
	elseif anchor == "RIGHT" then f:SetPoint("LEFT", owner, "RIGHT", OFFSET, 0)
	elseif anchor == "LEFT" then f:SetPoint("RIGHT", owner, "LEFT", -OFFSET, 0)
	else f:SetPoint("TOP", owner, "BOTTOM", 0, -OFFSET) end
	f:Show()
	return f
end

function Tooltip.Hide()
	if frame then frame.owner = nil; frame:Hide() end
end

function Tooltip.IsShown() return frame ~= nil and frame:IsShown() end
function Tooltip.Owner() return frame and frame.owner end
function Tooltip.Frame() return frame end
function Tooltip.Lines()
	local out = {}
	if frame then
		for _, fs in ipairs(frame.lines) do if fs:IsShown() then out[#out + 1] = fs:GetText() end end
	end
	return out
end

-- Shows the tooltip while the mouse is over `frame` (a hook: the frame keeps its own scripts). `source` is a content or
-- a function(owner) returning one.
function Tooltip.Attach(target, source, anchor)
	target:HookScript("OnEnter", function(self)
		local content = source
		if type(source) == "function" then content = source(self) end   -- nil: nothing to show (not `and/or`: it would fall back)
		if content ~= nil then Tooltip.Show(self, content, anchor) end
	end)
	target:HookScript("OnLeave", function() Tooltip.Hide() end)
	target:HookScript("OnHide", function(self) if Tooltip.Owner() == self then Tooltip.Hide() end end)
end

-- --- items and spells: the game's own tooltip -----------------------------------------------------------------------

local function own(owner, anchor)
	if type(anchor) == "table" then
		GameTooltip:SetOwner(owner, "ANCHOR_NONE")
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint(pointFor(GameTooltip, owner, anchor))
	else
		GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	end
end

-- The addon's lines under the game's content, in the game's colours: a secondary line (token text-2 or text-3) grey,
-- the others white.
local function addLines(extra)
	if not (extra and GameTooltip.AddLine) then return end
	for _, entry in ipairs(extra) do
		local token = tokenOf(entry)
		local r, g, b = Theme.GameColor((token == "text-3" or token == "text-2") and "muted" or "text")
		GameTooltip:AddLine(textOf(entry), r, g, b, true)
	end
end

-- The tooltip of an item (a link or an item id): the game's GameTooltip, which has the comparison with what is worn.
-- A link the client cannot show writes the item's id instead. `extra`: lines the addon adds under it (#391).
function Tooltip.Item(owner, link, anchor, extra)
	if not GameTooltip or not link then return false end
	own(owner, anchor)
	local shown
	if type(link) == "number" and GameTooltip.SetItemByID then shown = pcall(GameTooltip.SetItemByID, GameTooltip, link)
	elseif GameTooltip.SetHyperlink then shown = pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
	if not shown and GameTooltip.SetText then
		GameTooltip:SetText(type(link) == "number" and tostring(link) or (tostring(link):match("item:(%d+)") or tostring(link)))
	end
	addLines(extra)
	GameTooltip:Show()
	return true
end

-- The tooltip of a spell (a talent): the game's text of the spell, with the addon's `extra` lines under it.
function Tooltip.Spell(owner, spell, anchor, extra)
	if not (GameTooltip and GameTooltip.SetSpellByID and spell) then return false end
	own(owner, anchor)
	GameTooltip:SetSpellByID(spell)
	addLines(extra)
	GameTooltip:Show()
	return true
end

function Tooltip.HideItem()
	if GameTooltip then GameTooltip:Hide() end
end

function Tooltip.AttachItem(target, source, anchor)
	target:HookScript("OnEnter", function(self)
		local link = source
		if type(source) == "function" then link = source(self) end
		if link ~= nil then Tooltip.Item(self, link, anchor) end
	end)
	target:HookScript("OnLeave", function() Tooltip.HideItem() end)
end
