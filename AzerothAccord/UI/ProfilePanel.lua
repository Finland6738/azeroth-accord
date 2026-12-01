-- ProfilePanel: the panel of a guild's public profile, one column that reads in a small window (M20.5; SPEC-25 §9.2,
-- §11; DIS-06). Lua 5.1. Adapted from Azeroth Guild Finder (UI/GuildPage.lua), same owner, GPL-3.0 (ADR 0018), redrawn
-- with Accord's widgets and theme (ui-style §9): no parchment, no banner, no metal frame (Q148, Q163); the emblem in
-- Accord's container. The Discover page (UI/Discover.lua) and the members' read-only page draw with it; what it shows is
-- DiscoverModel.Lines, built from the answer only (ProfileEditorModel.Card), never from a record.
-- It never offers a whisper and never shows a member's name: the only contact is the Discord link, in a read-only field
-- that selects itself for Ctrl+C (DIS-06; the game cannot open a page).
--
--   Panel.Create(parent) -> panel
--   panel:Draw({ notes = { line... }, card = card | nil, lines = { line... }, name = guild name })   -> the height drawn
--     a line: { id, font, token, text, gap, tip, icon, copy } (DiscoverModel.Lines; notes use the same shape)
--   panel.shown = { id -> line } (the lines on screen, for the tests), panel.copyBox (the Discord field)
local ADDON_NAME, ns = ...
ns = ns or {}
local Panel = {}
ns.ProfilePanel, ns.modules = Panel, ns.modules or {}
ns.modules.ProfilePanel = Panel

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, max, min, floor = ipairs, math.max, math.min, math.floor

Panel.EMBLEM = 96
Panel.PAD = 16
Panel.WHEEL = 40
Panel.ICON = 16
Panel.COPY_HEIGHT = 36

local function holder(panel, i)
	local h = panel.pool[i]
	if h then return h end
	h = CreateFrame("Frame", nil, panel.body)
	h.icon = Widgets.Icon(h, nil, Panel.ICON, "text-2")
	h.icon:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -1)
	h.fs = Widgets.Text(h, "Body", "text-1", "LEFT")
	h.fs:SetWordWrap(true)
	if h.fs.SetJustifyV then h.fs:SetJustifyV("TOP") end
	h:EnableMouse(true)
	Widgets.Tooltip.Attach(h, function(self) return self.tip end)
	panel.pool[i] = h
	return h
end

function Panel.Create(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel.parts = Theme.Panel(panel, { radius = "medium", fill = "surface-1", border = false })
	panel.scroll = CreateFrame("ScrollFrame", nil, panel)
	panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", Panel.PAD, -Panel.PAD)
	panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -Panel.PAD, Panel.PAD)
	panel.body = CreateFrame("Frame", nil, panel.scroll)
	panel.body:SetSize(300, 1)
	panel.scroll:SetScrollChild(panel.body)
	panel.scroll:EnableMouseWheel(true)
	panel.scroll:SetScript("OnMouseWheel", function(scroll, delta)
		local range = max(0, (panel.height or 0) - (scroll:GetHeight() or 0))
		scroll:SetVerticalScroll(min(range, max(0, (scroll:GetVerticalScroll() or 0) - delta * Panel.WHEEL)))
	end)
	panel.emblem = ns.Emblem.Create(panel.body, Panel.EMBLEM)
	panel.pool, panel.shown = {}, {}
	-- the Discord link: a read-only field, selected on focus (Ctrl+C), with its hint
	panel.copyBox = Widgets.EditBox(panel.body, { width = 280, dense = true, maxLetters = 120 })
	local edit = panel.copyBox.edit
	edit:HookScript("OnTextChanged", function(self, userInput)   -- read-only: typing is undone, the link stays selected
		if userInput and self:GetText() ~= (panel.copyBox.url or "") then
			self:SetText(panel.copyBox.url or "")
			self:HighlightText()
		end
	end)
	edit:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
	edit:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
	Widgets.Tooltip.Attach(edit, { L["GPROF_PART_CONTACT"], L["COPY_HINT"] })
	panel.copyHint = Widgets.Text(panel.body, "Small", "text-3", "LEFT")
	panel.copyHint:SetText(L["COPY_HINT"])
	panel.copyBox:Hide()
	panel.copyHint:Hide()
	panel.Draw = Panel.Draw
	return panel
end

-- Places one line at `y` (points from the top of the body) in `width`; returns its height.
local function place(panel, h, line, y, width)
	local indent = 0
	if line.icon then
		ns.Assets.SetIcon(h.icon, line.icon, true)
		Theme.Tint(h.icon, line.token or "text-2")
		h.icon:Show()
		indent = Panel.ICON + 6
	else
		h.icon:Hide()
	end
	h.fs:SetFontObject(Theme.Font(line.font or "Body"))
	Theme.Text(h.fs, line.icon and "text-1" or (line.token or "text-1"))
	h.fs:ClearAllPoints()
	h.fs:SetPoint("TOPLEFT", h, "TOPLEFT", indent, 0)
	h.fs:SetPoint("RIGHT", h, "RIGHT", 0, 0)
	h.fs:SetText(line.text or "")
	h.tip = line.tip
	h:ClearAllPoints()
	h:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
	h:SetWidth(width)
	local height = max(Panel.ICON, floor((h.fs:GetStringHeight() or 14) + 0.5))
	h:SetHeight(height)
	h:Show()
	return height
end

-- Draws the notes (the state of the page), then the profile: the emblem and the lines. Returns the height drawn.
function Panel.Draw(panel, spec)
	spec = spec or {}
	local width = max(160, floor(panel.scroll:GetWidth() or 0) > 0 and floor(panel.scroll:GetWidth()) or 300)
	panel.body:SetWidth(width)
	panel.shown = {}
	local y, n = 0, 0
	for _, line in ipairs(spec.notes or {}) do
		n = n + 1
		y = y + (n > 1 and (line.gap or 4) or 0)
		y = y + place(panel, holder(panel, n), line, y, width)
		panel.shown[line.id or ("note" .. n)] = line
	end
	panel.copyBox:Hide()
	panel.copyHint:Hide()
	if spec.card then
		if n > 0 then y = y + 16 end
		panel.emblem:ClearAllPoints()
		panel.emblem:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
		panel.emblem:SetEmblem(spec.card.emb, spec.name or spec.card.name)
		panel.emblem:Show()
		y = y + Panel.EMBLEM + 4
		for _, line in ipairs(spec.lines or {}) do
			n = n + 1
			y = y + (line.gap or 4)
			local h = holder(panel, n)
			if line.copy then
				-- the Discord link: the field to copy from, and how (never a button that would open anything)
				h:Hide()
				panel.copyBox:ClearAllPoints()
				panel.copyBox:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
				panel.copyBox:SetWidth(min(width, 320))
				panel.copyBox.url = line.text
				panel.copyBox:SetText(line.text or "")
				panel.copyBox:Show()
				y = y + Panel.COPY_HEIGHT + 4
				panel.copyHint:ClearAllPoints()
				panel.copyHint:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
				panel.copyHint:SetPoint("RIGHT", panel.body, "RIGHT", 0, 0)
				panel.copyHint:Show()
				y = y + 16
			else
				y = y + place(panel, h, line, y, width)
			end
			panel.shown[line.id or ("line" .. n)] = line
		end
	else
		panel.emblem:Hide()
	end
	for i = n + 1, #panel.pool do panel.pool[i]:Hide() end
	panel.height = y + 8
	panel.body:SetHeight(max(1, panel.height))
	local range = max(0, panel.height - (panel.scroll:GetHeight() or 0))
	if (panel.scroll:GetVerticalScroll() or 0) > range then panel.scroll:SetVerticalScroll(range) end
	return panel.height
end

if ns.addon then ns.addon.ProfilePanel = Panel end
