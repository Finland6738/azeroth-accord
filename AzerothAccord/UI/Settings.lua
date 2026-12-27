-- Settings view (SPEC-04 §4, M6.1; restyled in M6.14): the look of the addon (the Appearance card: theme, neon effects,
-- animations, font), the contacts the player shares with the guild (M2.5, SPEC-05 CON-01, CON-02), the main character,
-- the declared absence (M8.3, SPEC-12 §3.4), the notices, the Roster columns, the sizes of the saved data with "Clear guild data", and the personal backup (M7.5,
-- SPEC-11 §4.3: Export and Import open UI/BackupBox.lua). Lua 5.1.
-- UI/SettingsModel.lua holds the options and the actions; this file only draws them, as Widgets.Cards in one to three
-- columns that fill the width of a page that scrolls (View.Grid, ui-style §9.13). One builder, Settings.Build(parent), serves both places: the Settings view of the panel (a view of the Shell)
-- and the canvas panel in the game's Settings window (registered at login when the client has
-- Settings.RegisterCanvasLayoutCategory), so they always show the same.
--
-- The BattleTag is read from the game and shown here; the Discord user name is typed (at most 32 characters, no links)
-- and used when the server does not give it natively. Both are always shared with the guild (owner decision D3): the
-- text says so and there is no switch. No page of the Settings switches a sharing off (ADR 0031).
--   View.Build(parent, opts) -> frame   the page selector (only with more than one page, and not in the panel: there the
--                                 pages are tabs of the shell's row, M13.7) and the pages; the Settings page's
--                                 controls are fields of the frame: .theme, .effects, .animations, .font (Appearance),
--                                 .battleTag, .discordEdit, .save, .status, .main, .checks[key], .columnChecks[i],
--                                 .sizes[i], .ahDelete, .ahStatus, .restore[card] (Restore defaults, #491) ...; frame:Refresh() re-reads every value
--   View.AddPage(id, def)         another page beside "Settings" (M6.15: Info): def = { label, order, build(frame, f) },
--                                 added while the files load, before any page is built; the selector (Widgets.Segmented)
--                                 appears once there are two pages
--   View.Grid(page, cards, width, most), View.PageWidth(scroll), View.ScrollPage(holder)   the parts the pages of
--                                 Settings lay their cards out with (UI/SharePanel.lua, UI/CommunitySettings.lua, UI/About.lua)
--   View.frame                    the frame of the Settings view of the panel (nil until it is shown once)
--   View.RegisterPanel()          adds the panel to the game's Settings window (once); false when the client has none
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.SettingsView, ns.modules = View, ns.modules or {}
ns.modules.SettingsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, type, pairs, max, min, floor, ceil = ipairs, type, pairs, math.max, math.min, math.floor, math.ceil

View.PAGE_WIDTH = 520           -- the width of a page that does not have one yet
View.MIN_COLUMN = 420           -- no column of cards is narrower, as long as there are two or more
View.MAX_COLUMNS = 3
View.CARD_PAD = 24              -- inside a card
View.CARD_GAP = 16              -- between cards, in both directions
View.PAGER_HEIGHT = 44          -- the page selector, when there is one
View.WHEEL_STEP = 40
View.MAX_SIZE_LINES = 12
View.PANEL_FRAME = "AzerothAccordSettingsPanel"
View.instances = {}             -- every page built (the panel's view, the game's Settings panel): refreshed together
View.pages = {}                 -- { id, label, order, build } in order

local function Model() return ns.SettingsModel end
-- true while the panel is the guild-less home (SPEC-25 §9.1): only the look and the pages for it show
local function guildless() return ns.Shell ~= nil and ns.Shell.Guildless ~= nil and ns.Shell.Guildless() end

---------------------------------------------------------------------------------------------------------------------
-- Small parts
---------------------------------------------------------------------------------------------------------------------
local INNER = View.PAGE_WIDTH - 2 * View.CARD_PAD   -- the width of a card's content

-- A card whose items stack from the top: card:Add(region, gap, x) places the region `gap` points under the previous one;
-- card:Layout() places them (hidden ones take no room) and sets the card's height from what it holds.
-- card:SetCardWidth(w) widens it: every item with a `fitWidth(region, width)` follows.
local function stackCard(page)
	local c = Widgets.Card(page, { width = View.PAGE_WIDTH, height = 100 })
	c.items = {}
	function c:Add(region, gap, x)
		self.items[#self.items + 1] = { region = region, gap = gap or 8, x = x or 0 }
		return region
	end
	function c:SetCardWidth(w)
		self:SetWidth(w)
		for _, it in ipairs(self.items) do
			if it.region.fitWidth then it.region.fitWidth(it.region, w - 2 * View.CARD_PAD - it.x) end
		end
	end
	function c:Layout()
		local y, first = View.CARD_PAD - 4, true
		for _, it in ipairs(self.items) do
			local r = it.region
			if r:IsShown() then
				if not first then y = y + it.gap end
				first = false
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", self, "TOPLEFT", View.CARD_PAD + it.x, -y)
				local h
				if r.GetObjectType and r:GetObjectType() == "FontString" then h = r:GetStringHeight() else h = r:GetHeight() end
				y = y + (h or 0)
			end
		end
		self:SetHeight(y + View.CARD_PAD - 4)
		return self:GetHeight()
	end
	return c
end

local function setWidth(region, width) region:SetWidth(width) end

local function text(parent, font, token)
	local fs = Widgets.Text(parent, font or "Body", token or "text-1", "LEFT")
	fs:SetWidth(INNER)
	fs:SetWordWrap(true)
	fs.fitWidth = setWidth
	return fs
end

-- A line of controls that wraps onto a new line when the card is narrow; it hides with its last shown control.
local function controlRow(card, ...)
	local row = CreateFrame("Frame", nil, card)
	row:SetSize(INNER, Widgets.HEIGHT.button)
	row.controls = { ... }
	for _, c in ipairs(row.controls) do c:SetParent(row) end
	function row.fitWidth(self, width)
		self:SetWidth(width)
		local shown = {}
		for _, c in ipairs(self.controls) do if c:IsShown() then shown[#shown + 1] = c end end
		self:SetHeight(max(1, Widgets.Flow(self, shown, width, Widgets.HEIGHT.button)))
		self:SetShown(#shown > 0)
	end
	row.fitWidth(row, INNER)
	return row
end

-- The title of a card, with its picture before it (usability pass, 2026-11-30).
local TITLE_ICON, TITLE_GAP = 20, 8
local function title(card, label, icon)
	local fs = text(card, "H2", "text-1")
	fs:SetText(label)
	if not icon then return card:Add(fs, 0) end
	fs:SetWidth(INNER - TITLE_ICON - TITLE_GAP)
	card.icon = Widgets.Icon(card, icon, TITLE_ICON, "accent-text")
	card.icon:SetPoint("RIGHT", fs, "LEFT", -TITLE_GAP, 0)
	return card:Add(fs, 0, TITLE_ICON + TITLE_GAP)
end

-- A line with a label at the left and a Widgets.Switch at the right; a click anywhere on it flips the switch.
-- :GetChecked(), :SetChecked(v) (silent), :Click(); onChange(on) after the player flips it.
local function switchRow(parent, label, tip, onChange)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(INNER, 32)
	row.switch = Widgets.Switch(row, { onChange = function(on) onChange(on, row) end })
	row.switch:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.label = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetPoint("RIGHT", row.switch, "LEFT", -12, 0)
	row.label:SetText(label)
	if tip then Widgets.Tooltip.Attach(row, tip, "RIGHT") end
	row:SetScript("OnClick", function(self) self.switch:Click() end)
	row.fitWidth = setWidth
	function row:GetChecked() return self.switch:IsOn() end
	function row:SetChecked(v) self.switch:SetOn(v, true) end
	return row
end

-- A line with a label at the left and a Widgets.Segmented at the right.
local function segmentRow(parent, label, items, onSelect)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(INNER, 32)
	row.seg = Widgets.Segmented(row, items, onSelect)
	row.seg:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.label = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetPoint("RIGHT", row.seg, "LEFT", -12, 0)
	row.label:SetText(label)
	-- in a card too narrow for both, the segments go under the label
	function row.fitWidth(self, width)
		self:SetWidth(width)
		-- the width of the whole word: the anchored label may be cut
		local measure = self.label.GetUnboundedStringWidth or self.label.GetStringWidth
		local stacked = (measure(self.label) or 0) + 12 + (self.seg:GetWidth() or 0) > width
		self.stacked = stacked
		self.label:ClearAllPoints()
		self.seg:ClearAllPoints()
		if stacked then
			self.label:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
			self.seg:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 0, 0)
		else
			self.seg:SetPoint("RIGHT", self, "RIGHT", 0, 0)
			self.label:SetPoint("LEFT", self, "LEFT", 0, 0)
			self.label:SetPoint("RIGHT", self.seg, "LEFT", -12, 0)
		end
		self:SetHeight(stacked and 54 or 32)
	end
	return row
end

-- A line with a label at the left and a Widgets.Select of the 24 hours at the right.
local function hourRow(parent, label, onSelect, width)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(INNER, 32)
	row.select = Widgets.Select(row, { width = width or 110, onSelect = onSelect })
	row.select:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.label = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetPoint("RIGHT", row.select, "LEFT", -12, 0)
	row.label:SetText(label)
	row.fitWidth = setWidth
	return row
end

local function say(fs, msg, token)
	Widgets.Say(fs, msg, token or "text-2")
end

---------------------------------------------------------------------------------------------------------------------
-- Restore defaults (#491)
---------------------------------------------------------------------------------------------------------------------
local function disarm(b)
	b.confirmArm = nil
	b:SetLabel(L["SET_RESTORE"])
end

-- The button of a card: "press, then Confirm"; leaving the page forgets the first press.
function View.RestoreButton(parent, run)
	local b = Widgets.Button(parent, { icon = ns.Assets.ActionIcon("SET_RESTORE"), text = L["SET_RESTORE"], style = "text",
		confirm = true, onClick = function(self)
			if not Widgets.Confirmed(self, "restore") then
				self:SetLabel(L["CONFIRM_BUTTON"])
				return
			end
			disarm(self)
			run()
		end })
	b:HookScript("OnHide", disarm)
	return b
end

-- Off while there is nothing to restore.
function View.RefreshRestore(b, atDefault)
	if atDefault then disarm(b) end
	b:SetEnabled(not atDefault)
end

local function restoreButton(f, card, group, gap)
	f.restore[group] = card:Add(View.RestoreButton(card, function()
		local ok, why = Model().RestoreGroup(group)
		if group == "look" then
			say(f.lookStatus, ok and "" or L["SET_LOOK_FAILED"]:format(tostring(why)), "err")
		end
		View:Refresh()
	end), gap or 10)
	return f.restore[group]
end

---------------------------------------------------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------------------------------------------------
-- The language row: the menu, "Game: … Accord: …", and the reload line while the saved choice differs from the table in
-- use (LANG-33). In combat the reload button is off, with the reason in its tooltip.
local function refreshLanguage(f)
	local M = Model()
	f.language.select:SetChoices(M.LanguageChoices())
	f.language.select:Select(M.GetLanguage(), true)
	f.languageLine:SetText(M.LanguageLine())
	local code, pending = M.LanguageAfterReload()
	f.languageAfter:SetShown(pending)
	f.languageReload:SetShown(pending)
	if pending then
		f.languageAfter:SetText(L["SET_LANG_AFTER"]:format(ns.Locales and ns.Locales.Name(code) or code))
		local combat = InCombatLockdown and InCombatLockdown() or false
		f.languageReload:SetEnabled(not combat)
	end
end

local function refreshLook(f)
	local M = Model()
	refreshLanguage(f)
	f.theme.seg:Select(M.GetLook("theme"))
	f.font.seg:Select(M.GetLook("font"))
	f.effects:SetChecked(M.GetLook("effects"))
	f.animations:SetChecked(M.GetLook("animations"))
	f.guildPanel:SetChecked(M.GetLook("guildPanel"))
	f.pageMenu.seg:Select(M.GetLook("pageMenu"))
	f.railLabels:SetChecked(M.GetLook("railLabels"))
	f.minimapButton:SetChecked(M.GetLook("minimapButton"))
	f.logos:SetChecked(M.GetLook("logos"))
	f.windowScale.select:Select(M.GetLook("windowScale"), true)
	f.vision.select:Select(M.GetLook("vision"), true)
end

local function refreshContacts(f)
	local C = ns.Contacts
	local tag = C and C:OwnBattleTag()
	f.battleTag:SetText(tag and L["SET_BATTLETAG"]:format(tag) or L["SET_BATTLETAG_UNKNOWN"])
	local typed = C and C:OwnDiscord() or ""
	if not f.discordEdit:HasFocus() then f.discordEdit:SetText(typed) end
	local mine = ns.Roster and ns.Roster:ByGUID(ns.Compat.Player.GUID())
	f.native:SetShown(mine ~= nil and mine.discordSource == "native")
end

local function refreshMain(f)
	local choices = Model().MainChoices()
	f.mainChoices = choices
	local current
	for _, c in ipairs(choices) do if c.isMain then current = c end end
	if current then
		f.main:SetText(L["SET_MAIN_CURRENT"]:format(current.name or "?", current.level or 0))
	else
		f.main:SetText(L["SET_MAIN_NONE"])
	end
	f.mainChoose:SetEnabled(#choices > 1)
end

-- The Absence card (SPEC-12 §3.4): only what this account declared itself (`:self`); hidden without a guild.
local function refreshAbsence(f)
	local A = ns.Absence
	local inGuild = A ~= nil and ns.Role ~= nil and ns.Role:InGuild() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
	local own = inGuild and A:Own() or nil
	local away = own ~= nil and own.away == true
	f.absenceCurrent:SetText(not inGuild and L["NOT_IN_GUILD"] or away and L["ABS_AWAY"]:format(A.DayText(own.day)) or L["ABS_NONE"])
	if not f.absenceEdit:HasFocus() then f.absenceEdit:SetText(away and ns.Dates.IsoDay(own.day) or "") end
	f.absenceSave:SetEnabled(inGuild)
	f.absenceClear:SetEnabled(away)
	f.absenceStatus:SetShown((f.absenceStatus:GetText() or "") ~= "")
end

local function refreshNotices(f)
	local M = Model()
	for _, o in ipairs(M.OPTIONS) do
		local check = f.checks[o.key]
		if check then
			check:SetChecked(M.Get(o.key))
			check:SetShown(M.Visible(o.key))
		end
	end
	-- the outputs of the notices (M9.3) show only while the switch `actions` is on; off, the card is the one of M5
	local on = ns.Notify ~= nil and ns.Notify.Enabled()
	for module, row in pairs(f.noticeOutputs) do
		f.noticeHeads[module]:SetShown(on)
		for output, check in pairs(row) do
			check:SetChecked(M.GetOutput(module, output))
			check:SetShown(on)
		end
	end
	for _, k in pairs(f.noticeKinds) do
		k.row:SetChecked(M.GetKind(k.module, k.kind))
		k.row:SetShown(on)
	end
	-- the quiet hours (M9.4): each end offers every hour but the other one
	local q = f.quiet
	q.head:SetShown(on)
	for _, key in ipairs({ "on", "instances" }) do
		q[key]:SetChecked(M.GetQuiet(key))
		q[key]:SetShown(on)
	end
	for key, other in pairs({ from = "to", to = "from" }) do
		local choices = {}
		for hour = 0, 23 do
			if hour ~= M.GetQuiet(other) then choices[#choices + 1] = { id = hour, text = ("%02d:00"):format(hour) } end
		end
		q[key].select:SetChoices(choices)
		q[key].select:Select(M.GetQuiet(key), true)
		q[key]:SetShown(on)
	end
	f.noticeNote:SetText(on and L["SET_NOTIFY_NOTE_CENTRE"] or L["SET_NOTIFY_NOTE"])
	-- the place of the on-screen notices (UI/Toast.lua): an example to drag, and back to the bottom left
	f.toastSample:SetShown(on)
	f.toastReset:SetShown(on)
	f.toastReset:SetEnabled(ns.Toast ~= nil and ns.Toast:Moved())
	f.toastSeconds.select:Select(M.GetToastSeconds(), true)
	f.toastSeconds:SetShown(on)
end

local function refreshWords(f)
	local CW = ns.ChatWords
	if not (CW and f.wordsCard) then return end
	f.wordsName:SetChecked(CW:NameOn())
	local words = CW:Words()
	for i, row in ipairs(f.wordRows) do
		row.word = words[i]
		row.label:SetText(words[i] or "")
		row:SetShown(words[i] ~= nil)
	end
	f.wordsAdd:SetEnabled(#words < CW.MAX_WORDS)
	f.wordsStatus:SetShown((f.wordsStatus:GetText() or "") ~= "")
end

local function refreshColumns(f)
	local choices = Model().ColumnChoices()
	f.columnChoices = choices
	local shown = {}
	for i, c in ipairs(choices) do
		local chip = f.columnChecks[i]
		if not chip then
			chip = Widgets.Chip(f.columnsBox, { onClick = function(self)
				if self.columnId then Model().ToggleColumn(self.columnId) end
			end })
			f.columnChecks[i] = chip
		end
		chip.columnId = c.id
		chip:SetLabel(L[c.label])
		chip:SetSelected(c.on)
		chip:SetEnabled(not c.always)
		chip:Show()
		shown[i] = chip
	end
	for i = #choices + 1, #f.columnChecks do f.columnChecks[i]:Hide() end
	-- the chips flow in the card (its fitWidth): a chosen one is wider by its check
	f.columnsShown = shown
	f.columnsBox:SetShown(#choices > 0)
	f.columnsReset:SetShown(#choices > 0)
	f.columnsNone:SetShown(#choices == 0)
end

-- The lines of the "Saved data" card.
function View.SizeLines()
	local M = Model()
	local s = M.Sizes()
	local lines = {
		L["SET_DATA_ACCOUNT"]:format(M.FormatBytes(s.account), s.guilds),
		L["SET_DATA_CHAR"]:format(M.FormatBytes(s.char)),
	}
	if not (ns.Role and ns.Role:InGuild()) then
		lines[#lines + 1] = L["SET_DATA_NOGUILD"]
	elseif not s.guild then
		lines[#lines + 1] = L["SET_DATA_NONE"]
	else
		lines[#lines + 1] = L["SET_DATA_GUILD"]:format(M.FormatBytes(s.guild))
		for _, p in ipairs(s.parts) do
			if #lines >= View.MAX_SIZE_LINES then break end
			if p.records then
				lines[#lines + 1] = "   " .. L["SET_DATA_PART_RECORDS"]:format(p.name, M.FormatBytes(p.bytes), p.records)
			else
				lines[#lines + 1] = "   " .. L["SET_DATA_PART"]:format(p.name, M.FormatBytes(p.bytes))
			end
		end
	end
	return lines
end

local function refreshData(f)
	local lines = View.SizeLines()
	for i, fs in ipairs(f.sizes) do
		fs:SetText(lines[i] or "")
		fs:SetShown(lines[i] ~= nil)
	end
	local hidden = ns.Board and ns.Board.Enabled() and ns.Board:HiddenCount() or 0
	if hidden > 0 then f.unhide:SetLabel(L["SET_BOARD_UNHIDE"]:format(hidden)) end
	f.unhide:SetShown(hidden > 0)
	local ah = ns.AH ~= nil and ns.AH.Enabled()
	f.ahText:SetShown(ah)
	f.ahDelete:SetShown(ah)
	if not ah then f.ahStatus:Hide() end
	local paused = ns.Sync ~= nil and ns.Sync:Paused()
	f.syncPauseLine:SetText(paused and L["SET_SYNC_PAUSED_NOW"] or L["SET_SYNC_PAUSE_NOTE"])
end

-- The Backup card (SPEC-11 §4.3): no export in the demo, no import in the demo nor with read-only data; the card says why.
local function refreshBackup(f)
	local B = ns.Backup
	local demo = ns.Demo ~= nil and ns.Demo:IsActive()
	local blocked = "db"
	if B then blocked = B:ImportBlocked() end
	f.backupExport:SetEnabled(B ~= nil and not demo)
	f.backupImport:SetEnabled(blocked == nil)
	-- other people's data is in the text once the blacklist has an entry (#523)
	local people = B and B:PeopleWarning()
	f.backupWarning:SetText(people and (L["BACKUP_WARNING"] .. "\n" .. people) or L["BACKUP_WARNING"])
	if demo then
		say(f.backupNote, L["BACKUP_NO_DEMO"], "warn")
	elseif blocked == "read-only" then
		say(f.backupNote, L["BACKUP_READONLY"], "warn")
	else
		say(f.backupNote, "")
	end
	f.backupNote:SetShown((f.backupNote:GetText() or "") ~= "")
end

-- How many columns of cards fit in `width` (at most `most`, View.MAX_COLUMNS), and how wide each one is.
function View.Columns(width, most)
	local n = max(1, min(most or View.MAX_COLUMNS, floor((width + View.CARD_GAP) / (View.MIN_COLUMN + View.CARD_GAP))))
	return n, floor((width - View.CARD_GAP * (n - 1)) / n)
end

-- The shown cards in their order, each one in the column that is shortest so far (the leftmost of equals), from `top`
-- points under the top of `page`. Every card is as wide as a column and as tall as what it shows now; card.top is where
-- it starts. Returns the height of the page down to the end of the longest column.
function View.Grid(page, cards, width, most, top)
	top = top or 0
	local n, w = View.Columns(width, most)
	local ends = {}
	for i = 1, n do ends[i] = top end
	page:SetWidth(width)
	for _, card in ipairs(cards) do
		if card:IsShown() then
			card:SetCardWidth(w)
			local h = card:Layout()
			local col = 1
			for i = 2, n do if ends[i] < ends[col] then col = i end end
			card.top = ends[col]
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", page, "TOPLEFT", (col - 1) * (w + View.CARD_GAP), -card.top)
			ends[col] = card.top + h + View.CARD_GAP
		end
	end
	local height = top
	for i = 1, n do height = max(height, ends[i] - View.CARD_GAP) end
	return height
end

-- The width the cards of a page have: the scroll's, once the client has given it one.
function View.PageWidth(scroll)
	local w = scroll:GetWidth() or 0
	return w > 0 and w or View.PAGE_WIDTH
end

-- A page that scrolls with the wheel and fills `holder`: returns the scroll and the page. state[key] is the height of
-- the page; onWidth() runs when the page changes size, to lay the cards out again.
function View.ScrollPage(holder, state, key, onWidth)
	local scroll = CreateFrame("ScrollFrame", nil, holder)
	scroll:SetAllPoints(holder)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(View.PAGE_WIDTH, 100)
	scroll:SetScrollChild(page)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, (state[key] or 0) - (self:GetHeight() or 0))
		local v = (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP
		self:SetVerticalScroll(min(range, max(0, v)))
	end)
	scroll:SetScript("OnSizeChanged", function() onWidth() end)
	return scroll, page
end

-- Sets the height of a page and keeps the scroll inside it.
function View.SetPageHeight(scroll, page, height)
	page:SetHeight(max(1, height))
	local range = max(0, height - (scroll:GetHeight() or 0))
	if (scroll:GetVerticalScroll() or 0) > range then scroll:SetVerticalScroll(range) end
end

local function layout(f)
	f.pageHeight = max(1, View.Grid(f.page, f.cards, View.PageWidth(f.scroll)) + 8)
	View.SetPageHeight(f.scroll, f.page, f.pageHeight)
end

-- Scrolls the page of frame `f` to `card` (laid out by refresh).
local function scrollTo(f, card)
	local range = max(0, (f.pageHeight or 0) - (f.scroll:GetHeight() or 0))
	f.scroll:SetVerticalScroll(min(range, card.top or 0))
end

local function refresh(f)
	refreshLook(f)
	refreshContacts(f)
	refreshMain(f)
	refreshAbsence(f)
	refreshNotices(f)
	refreshWords(f)
	refreshColumns(f)
	refreshData(f)
	refreshBackup(f)
	for group, button in pairs(f.restore) do View.RefreshRestore(button, Model().IsGroupDefault(group)) end
	-- without a guild only the look stays (SPEC-25 §9.1, Q154): contacts, main, absence, notices, columns, data and backup
	-- belong to a guild
	local none = guildless()
	for _, card in ipairs(f.cards or {}) do card:SetShown(not none or card == f.lookCard) end
	layout(f)
end

-- The Settings view of the panel, scrolled to the Absence card (a row of the Action Center).
function View:ShowAbsence()
	if not (ns.Shell and ns.Shell:OpenView("settings")) then return false end
	local f = self.frame
	if not f then return true end
	self:ShowPage(f, "settings")
	refresh(f)
	scrollTo(f, f.absenceCard)
	return true
end

-- Refreshes every page that is on screen (a change in one is visible in the other). A hidden page refreshes when it is
-- shown: the sizes of a big guild take a moment to count, and nobody sees them while the page is hidden.
function View:Refresh()
	for _, f in ipairs(View.instances) do
		if f:IsVisible() then refresh(f) end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------------------------------------------------
-- A look value changed on the page: saved at once (Theme repaints on CONFIG_CHANGED); a refusal is said under the card.
-- The language menu: saves the choice; the text changes after a reload (LANG-33).
function View:SetLanguage(f, code)
	local ok, why = Model().SetLanguage(code)
	if ok then
		say(f.lookStatus, "")
	else
		say(f.lookStatus, L["SET_LOOK_FAILED"]:format(tostring(why)), "err")
	end
	refreshLanguage(f)
	if f.cards then layout(f) end
	return ok
end

-- "Reload now": ReloadUI out of combat only (it is not protected, but a reload in combat would drop the fight's state).
function View:ReloadForLanguage(f)
	if InCombatLockdown and InCombatLockdown() then
		say(f.lookStatus, L["SET_LANG_COMBAT"], "err")
		return false
	end
	if type(ReloadUI) == "function" then ReloadUI() end
	return true
end

function View:SetLook(f, key, value)
	local ok, why = Model().SetLook(key, value)
	if ok then
		say(f.lookStatus, "")
	else
		say(f.lookStatus, L["SET_LOOK_FAILED"]:format(tostring(why)), "err")
		refreshLook(f)
	end
	return ok
end

function View:Save(f)
	f = f or self.frame
	local ok, why = ns.Contacts:SetDiscord(f.discordEdit:GetText() or "")
	if ok then
		say(f.status, why == "cleared" and L["SET_CLEARED"] or L["SET_SAVED"], "ok")
	else
		say(f.status, L["SET_INVALID"], "err")
	end
	f.discordEdit:ClearFocus()
	return ok
end

-- Saves the typed return date (or clears with `day` 0) and says where it went.
function View:SaveAbsence(f, day)
	f = f or self.frame
	local A = ns.Absence
	local why
	if day == nil then day, why = A.ParseDate(f.absenceEdit:GetText() or "") end
	local ok, sent = false, why
	if day then ok, sent = A:Declare(day) end
	f.absenceEdit:ClearFocus()
	if ok then
		say(f.absenceStatus, A.SavedText(day, sent), "ok")
	else
		say(f.absenceStatus, A.ErrorText(sent), "err")
	end
	if ok then View:Refresh() end   -- a refused date stays in the field, to be corrected
	return ok
end

-- Adds the typed word to the chat words (#510) and says where it went.
function View:AddWord(f)
	f = f or self.frame
	local CW = ns.ChatWords
	local ok, why = CW:Add(f.wordsEdit:GetText() or "")
	if ok then
		f.wordsEdit:SetText("")
		say(f.wordsStatus, L["CW_ADDED"], "ok")
	else
		say(f.wordsStatus, L["CW_ERR_" .. string.upper(tostring(why or "bad"))] or L["CW_ERR_BAD"], "err")
	end
	f.wordsEdit:ClearFocus()
	View:Refresh()
	return ok
end

function View:ChooseMain(f, anchor)
	local items = {}
	for _, c in ipairs(f.mainChoices or {}) do
		items[#items + 1] = { text = ("%s (%d)"):format(c.name or "?", c.level or 0), checked = c.isMain, onClick = function()
			local ok = Model().SetMain(c.guid)
			if ok then
				say(f.mainStatus, L["SET_MAIN_SAVED"]:format(c.name or "?"), "ok")
			else
				say(f.mainStatus, L["SET_MAIN_FAILED"], "err")
			end
			View:Refresh()
		end }
	end
	Widgets.Menu.Show(anchor, items)
end

-- `/accord backup`: the Settings page of the panel, scrolled to the Backup card.
function View:ShowBackup()
	local f = self.frame
	if not f then return false end
	self:ShowPage(f, "settings")
	refresh(f)
	scrollTo(f, f.backupCard)
	return true
end

-- The Settings view of the panel, scrolled to the card "main" or "contacts" (an item of the welcome checklist, M12.4).
function View:ShowCard(which)
	if not (ns.Shell and ns.Shell:OpenView("settings")) then return false end
	local f = self.frame
	if not f then return true end
	self:ShowPage(f, "settings")
	refresh(f)
	scrollTo(f, which == "main" and f.mainCard or f.contactsCard)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Build: the Settings page
---------------------------------------------------------------------------------------------------------------------
local function buildLook(f, page)
	local M = Model()
	local card = stackCard(page)
	f.lookTitle = title(card, L["SET_LOOK_TITLE"], "palette")
	f.lookText = card:Add(text(card, "Small", "text-3"), 6)
	f.lookText:SetText(L["SET_LOOK_TEXT"])
	-- the interface language (SPEC-27 §4, M23.2): Automatic and the languages offered, each under its own name
	f.language = card:Add(hourRow(card, L["SET_LANG"], function(v)
		if v ~= M.GetLanguage() then View:SetLanguage(f, v) end
	end, 250), 14)
	Widgets.Tooltip.Attach(f.language.select, { L["SET_LANG"], L["SET_LANG_TIP"] }, "LEFT")
	f.languageLine = card:Add(text(card, "Small", "text-3"), 6)
	f.languageNames = card:Add(text(card, "Small", "text-3"), 2)
	f.languageNames:SetText(L["SET_LANG_NAMES"])
	f.languageAfter = Widgets.Text(card, "Small", "accent-text", "LEFT")
	f.languageAfter:SetWordWrap(true)
	f.languageAfter:SetWidth(INNER - 140)
	f.languageReload = Widgets.Button(card, { text = L["SET_LANG_RELOAD"], style = "tonal", onClick = function() View:ReloadForLanguage(f) end })
	Widgets.Tooltip.Attach(f.languageReload, function()
		if InCombatLockdown and InCombatLockdown() then return { L["SET_LANG_RELOAD"], L["SET_LANG_COMBAT"] } end
	end, "RIGHT")
	f.languageRow = card:Add(controlRow(card, f.languageAfter, f.languageReload), 6)
	local themes = {}
	for i, id in ipairs(M.LOOK.theme.values) do themes[i] = { id = id, text = L["THEME_" .. id:upper()] } end
	f.theme = card:Add(segmentRow(card, L["SET_LOOK_THEME"], themes, function(id)
		if id ~= M.GetLook("theme") then View:SetLook(f, "theme", id) end
	end), 14)
	-- a menu, not a slider: the slider would move under the pointer while the window it is in changes size
	local sizes = {}
	for i, v in ipairs(M.LOOK.windowScale.values) do sizes[i] = { id = v, text = L["SET_LOOK_SCALE_VALUE"]:format(v) } end
	f.windowScale = card:Add(hourRow(card, L["SET_LOOK_SCALE"], function(v)
		if v ~= M.GetLook("windowScale") then View:SetLook(f, "windowScale", v) end
	end), 8)
	f.windowScale.select:SetChoices(sizes)
	f.windowScale.icon = Widgets.Icon(f.windowScale, "format_size", 18, "text-2")
	f.windowScale.icon:SetPoint("RIGHT", f.windowScale.select, "LEFT", -8, 0)
	Widgets.Tooltip.Attach(f.windowScale.select, { L["SET_LOOK_SCALE"], L["SET_LOOK_SCALE_TIP"] }, "LEFT")
	-- colour vision (ui-style §10, owner 2026-12-01): apart from the theme, a menu because the names are long
	local visions = {}
	for i, v in ipairs(M.LOOK.vision.values) do visions[i] = { id = v, text = L["SET_LOOK_VISION_" .. v:upper()] } end
	f.vision = card:Add(hourRow(card, L["SET_LOOK_VISION"], function(v)
		if v ~= M.GetLook("vision") then View:SetLook(f, "vision", v) end
	end, 250), 8)
	f.vision.select:SetChoices(visions)
	Widgets.Tooltip.Attach(f.vision.select, { L["SET_LOOK_VISION"], L["SET_LOOK_VISION_TIP"] }, "LEFT")
	f.effects = card:Add(switchRow(card, L["SET_LOOK_EFFECTS"], { L["SET_LOOK_EFFECTS"], L["SET_LOOK_EFFECTS_TIP"] },
		function(on) View:SetLook(f, "effects", on) end), 8)
	f.animations = card:Add(switchRow(card, L["SET_LOOK_ANIMATIONS"], { L["SET_LOOK_ANIMATIONS"], L["SET_LOOK_ANIMATIONS_TIP"] },
		function(on) View:SetLook(f, "animations", on) end), 8)
	-- the pages of a section (issue #755, SPEC-04 §10): a menu at the side or the tabs at the top; it shows at once
	f.pageMenu = card:Add(segmentRow(card, L["SET_LOOK_PAGES"], { { id = "side", text = L["SET_LOOK_PAGES_SIDE"] },
		{ id = "top", text = L["SET_LOOK_PAGES_TOP"] } }, function(id)
		if id ~= M.GetLook("pageMenu") then View:SetLook(f, "pageMenu", id) end
	end), 8)
	Widgets.Tooltip.Attach(f.pageMenu, { L["SET_LOOK_PAGES"], L["SET_LOOK_PAGES_TIP"] }, "LEFT")
	f.railLabels = card:Add(switchRow(card, L["SET_LOOK_RAIL_LABELS"], { L["SET_LOOK_RAIL_LABELS"], L["SET_LOOK_RAIL_LABELS_TIP"] },
		function(on) View:SetLook(f, "railLabels", on) end), 8)
	f.minimapButton = card:Add(switchRow(card, L["SET_LOOK_MINIMAP"], { L["SET_LOOK_MINIMAP"], L["SET_LOOK_MINIMAP_TIP"] },
		function(on) View:SetLook(f, "minimapButton", on) end), 8)
	f.guildPanel = card:Add(switchRow(card, L["SET_LOOK_GUILD_PANEL"], { L["SET_LOOK_GUILD_PANEL"], L["SET_LOOK_GUILD_PANEL_TIP"] },
		function(on) View:SetLook(f, "guildPanel", on) end), 8)
	-- the guilds' custom logos (#401): off, every guild shows its standard emblem
	f.logos = card:Add(switchRow(card, L["SET_LOOK_LOGOS"], { L["SET_LOOK_LOGOS"], L["SET_LOOK_LOGOS_TIP"] },
		function(on) View:SetLook(f, "logos", on) end), 8)
	f.font = card:Add(segmentRow(card, L["SET_LOOK_FONT"], { { id = "addon", text = L["SET_LOOK_FONT_ADDON"] },
		{ id = "game", text = L["SET_LOOK_FONT_GAME"] } }, function(id)
		if id ~= M.GetLook("font") then View:SetLook(f, "font", id) end
	end), 8)
	f.fontNote = card:Add(text(card, "Small", "text-3"), 6)
	f.fontNote:SetText(L["SET_LOOK_FONT_NOTE"])
	f.lookStatus = card:Add(text(card, "Small", "text-2"), 6)
	restoreButton(f, card, "look", 8)
	return card
end

local function buildContacts(f, page)
	local card = stackCard(page)
	f.title = title(card, L["SET_CONTACTS"], "contacts")
	f.explain = card:Add(text(card, "Body", "text-2"), 8)
	f.explain:SetText(L["SET_CONTACTS_TEXT"])
	f.battleTag = card:Add(text(card, "BodyMedium", "text-1"), 14)
	f.discordLabel = card:Add(text(card, "Eyebrow", "text-3"), 14)
	f.discordLabel:SetText(L["SET_DISCORD"])
	f.discordBox = card:Add(Widgets.EditBox(card, { width = 240, maxLetters = ns.Contacts and ns.Contacts.DISCORD_MAX or 32,
		onEnter = function() View:Save(f) end }), 6)
	local edit = f.discordBox.edit
	edit:HookScript("OnEscapePressed", function() refresh(f) end)
	f.discordEdit = edit
	f.save = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_SAVE"), text = L["SET_SAVE"], style = "tonal", onClick = function() View:Save(f) end })
	f.save:SetPoint("LEFT", f.discordBox, "RIGHT", 10, 0)
	f.status = card:Add(text(card, "Small", "text-2"), 8)
	f.native = card:Add(text(card, "Small", "text-3"), 6)
	f.native:SetText(L["SET_DISCORD_NATIVE"])
	return card
end

local function buildMain(f, page)
	local card = stackCard(page)
	f.mainTitle = title(card, L["SET_MAIN_TITLE"], "star")
	f.mainText = card:Add(text(card, "Body", "text-2"), 8)
	f.mainText:SetText(L["SET_MAIN_TEXT"])
	f.main = card:Add(text(card, "BodyMedium", "text-1"), 12)
	f.mainChoose = card:Add(Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_MAIN_CHOOSE"), text = L["SET_MAIN_CHOOSE"], style = "tonal", onClick = function(b) View:ChooseMain(f, b) end }), 8)
	f.mainStatus = Widgets.Text(card, "Small", "text-2", "LEFT")
	f.mainStatus:SetPoint("LEFT", f.mainChoose, "RIGHT", 12, 0)
	f.mainStatus:SetPoint("RIGHT", card, "RIGHT", -View.CARD_PAD, 0)
	f.mainStatus:SetWordWrap(true)
	return card
end

local function buildAbsence(f, page)
	local card = stackCard(page)
	f.absenceCard = card
	f.absenceTitle = title(card, L["ABS_TITLE"], "event_busy")
	f.absenceText = card:Add(text(card, "Body", "text-2"), 8)
	f.absenceText:SetText(L["SET_ABSENCE_TEXT"])
	f.absenceCurrent = card:Add(text(card, "BodyMedium", "text-1"), 12)
	f.absenceBox = Widgets.EditBox(card, { width = 160, maxLetters = 10, placeholder = L["ABS_DATE_HINT"],
		onEnter = function() View:SaveAbsence(f) end })
	f.absenceEdit = f.absenceBox.edit
	f.absenceSave = Widgets.Button(card, { icon = ns.Assets.ActionIcon("ABS_SAVE"), text = L["ABS_SAVE"], style = "tonal", onClick = function() View:SaveAbsence(f) end })
	f.absenceClear = Widgets.Button(card, { text = L["ABS_CLEAR"], style = "text", onClick = function() View:SaveAbsence(f, 0) end })
	f.absenceRow = card:Add(controlRow(card, f.absenceBox, f.absenceSave, f.absenceClear), 8)
	f.absenceStatus = card:Add(text(card, "Small", "text-2"), 8)
	return card
end

-- The notices card: per module a heading, its three outputs and its switches (M9.3); the two bank options of M5 are the
-- switches of the module `bank`. Under them the quiet hours (M9.4).
local function buildNotices(f, page)
	local card = stackCard(page)
	local M = Model()
	f.noticeTitle = title(card, L["SET_NOTIFY_TITLE"], "notifications")
	f.noticeOutputs, f.noticeHeads, f.noticeKinds = {}, {}, {}
	local function option(o)
		if f.checks[o.key] then return end
		f.checks[o.key] = card:Add(switchRow(card, L[o.label], { L[o.label], L[o.tip] },
			function(on) M.Set(o.key, on) end), 6)
	end
	for _, def in ipairs(M.NoticeModules()) do
		local module = def.id
		local head = card:Add(text(card, "Eyebrow", "text-3"), 14)
		head:SetText(L[def.label])
		f.noticeHeads[module], f.noticeOutputs[module] = head, {}
		for _, output in ipairs(def.outputs or ns.Notify.OUTPUTS) do
			local key = "SET_NOTICE_" .. output:upper()
			f.noticeOutputs[module][output] = card:Add(switchRow(card, L[key], { L[key], L[key .. "_TIP"] },
				function(on) M.SetOutput(module, output, on) end), 6)
		end
		for _, k in ipairs(def.kinds) do
			if k.option then
				option(M.OPTION[k.option])
			elseif k.level ~= "quiet" and k.off and M.KindShown(k) then
				local row = card:Add(switchRow(card, L[k.off], nil, function(on) M.SetKind(module, k.id, on) end), 6)
				f.noticeKinds[module .. "." .. k.id] = { row = row, module = module, kind = k.id }
			end
		end
	end
	for _, o in ipairs(M.OPTIONS) do
		if o.group == "notifications" then option(o) end
	end
	local q = {}
	f.quiet = q
	q.head = card:Add(text(card, "Eyebrow", "text-3"), 14)
	q.head:SetText(L["SET_QUIET"])
	local function toggle(key, label)
		q[key] = card:Add(switchRow(card, L[label], { L[label], L[label .. "_TIP"] },
			function(on) M.SetQuiet(key, on) end), 6)
	end
	local function hour(key, label)
		q[key] = card:Add(hourRow(card, L[label], function(value) M.SetQuiet(key, value) end), 6)
	end
	toggle("on", "SET_QUIET")
	hour("from", "SET_QUIET_FROM")
	hour("to", "SET_QUIET_TO")
	toggle("instances", "SET_QUIET_INSTANCES")
	-- how long an on-screen notice stays (#491)
	f.toastSeconds = card:Add(hourRow(card, L["SET_TOAST_SECONDS"], function(v) M.SetToastSeconds(v) end, 200), 14)
	local durations = {}
	for i, v in ipairs(M.TOAST_SECONDS) do
		durations[i] = { id = v, text = v == 0 and L["SET_TOAST_UNTIL_CLOSED"] or L["SET_TOAST_SECONDS_VALUE"]:format(v) }
	end
	f.toastSeconds.select:SetChoices(durations)
	f.toastSample = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_TOAST_SAMPLE"), text = L["SET_TOAST_SAMPLE"], style = "tonal", width = 220,
		onClick = function() if ns.Toast then ns.Toast:ShowSample() end end })
	f.toastReset = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_TOAST_RESET"), text = L["SET_TOAST_RESET"], style = "text", width = 180,
		onClick = function() if ns.Toast then ns.Toast:ResetPosition() end end })
	f.toastRow = card:Add(controlRow(card, f.toastSample, f.toastReset), 14)
	f.noticeNote = card:Add(text(card, "Small", "text-3"), 8)
	f.noticeNote:SetText(L["SET_NOTIFY_NOTE"])
	restoreButton(f, card, "notices")
	return card
end

-- The chat words card (#510, SPEC-13 §7): the words that give a notice in guild chat, and the character's name. A row per
-- word (at most ChatWords.MAX_WORDS) with an icon that removes it; the field and the Add button under the switch.
local function buildWords(f, page)
	local card = stackCard(page)
	local CW = ns.ChatWords
	f.wordsCard = card
	f.wordsTitle = title(card, L["CW_TITLE"], "forum")
	f.wordsText = card:Add(text(card, "Body", "text-2"), 8)
	f.wordsText:SetText(L["CW_TEXT"])
	f.wordsName = card:Add(switchRow(card, L["CW_NAME"], { L["CW_NAME"], L["CW_NAME_TIP"] },
		function(on) CW:SetName(on) end), 8)
	f.wordsBox = Widgets.EditBox(card, { width = 200, maxLetters = CW.MAX_LEN, placeholder = L["CW_HINT"],
		onEnter = function() View:AddWord(f) end })
	f.wordsEdit = f.wordsBox.edit
	f.wordsAdd = Widgets.Button(card, { icon = ns.Assets.ActionIcon("CW_ADD"), text = L["CW_ADD"], style = "tonal",
		onClick = function() View:AddWord(f) end })
	f.wordsRow = card:Add(controlRow(card, f.wordsBox, f.wordsAdd), 8)
	f.wordsStatus = card:Add(text(card, "Small", "text-2"), 8)
	f.wordRows = {}
	for i = 1, CW.MAX_WORDS do
		local row = CreateFrame("Frame", nil, card)
		row:SetSize(INNER, 32)
		row.remove = Widgets.IconButton(row, { icon = ns.Assets.ActionIcon("CW_REMOVE"), dense = true, tooltip = L["CW_REMOVE"] })
		row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.label = Widgets.Text(row, "Body", "text-1", "LEFT")
		row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
		row.label:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
		row.fitWidth = setWidth
		row.remove:SetScript("OnClick", function() if row.word then CW:Remove(row.word) end end)
		f.wordRows[i] = card:Add(row, 2)
	end
	return card
end

local function buildColumns(f, page)
	local card = stackCard(page)
	f.columnsTitle = title(card, L["SET_COLUMNS_TITLE"], "view_column")
	f.columnsText = card:Add(text(card, "Body", "text-2"), 8)
	f.columnsText:SetText(L["SET_COLUMNS_TEXT"])
	f.columnsAnchor = f.columnsText
	f.columnsNone = card:Add(text(card, "Small", "text-3"), 8)
	f.columnsNone:SetText(L["SET_COLUMNS_NONE"])
	f.columnsBox = card:Add(CreateFrame("Frame", nil, card), 12)
	f.columnsBox:SetSize(INNER, Widgets.HEIGHT.small)
	function f.columnsBox.fitWidth(box, width)
		box:SetWidth(width)
		box:SetHeight(max(1, Widgets.Flow(box, f.columnsShown or {}, width)))
	end
	f.columnsReset = restoreButton(f, card, "columns")
	return card
end

local function disarmAuction(b)
	b.confirmArm = nil
	b:SetLabel(L["SET_AH_DELETE"])
end

function View:PressAuctionDelete(f)
	local b = f.ahDelete
	if not Widgets.Confirmed(b, "auction") then
		b:SetLabel(L["CONFIRM_BUTTON"])
		f.ahStatus:Hide()
		return false
	end
	disarmAuction(b)
	local scans, favs = ns.AH.Clear()
	say(f.ahStatus, L["SET_AH_DELETED"]:format(scans, favs), "ok")
	f.ahStatus:Show()
	View:Refresh()
	return true
end

local function buildData(f, page)
	local card = stackCard(page)
	f.dataTitle = title(card, L["SET_DATA_TITLE"], "database")
	f.dataText = card:Add(text(card, "Body", "text-2"), 8)
	f.dataText:SetText(L["SET_DATA_TEXT"])
	for i = 1, View.MAX_SIZE_LINES do
		f.sizes[i] = card:Add(text(card, "MonoSmall", "text-2"), i == 1 and 10 or 3)
	end
	-- "Delete my auction scans" (M35.9, SPEC-32 §13): press, then Confirm; only with the switch of the Auction house page on
	f.ahText = card:Add(text(card, "Small", "text-3"), 14)
	f.ahText:SetText(L["SET_AH_DELETE_TEXT"])
	f.ahDelete = card:Add(Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_AH_DELETE"), text = L["SET_AH_DELETE"],
		style = "text", confirm = true, width = 320, onClick = function() View:PressAuctionDelete(f) end }), 4)
	f.ahDelete:HookScript("OnHide", disarmAuction)
	f.ahStatus = card:Add(text(card, "Small", "text-2"), 4)
	f.ahStatus:Hide()
	-- the authors whose posts of the buy and sell board are hidden on this computer (SPEC-17 §6.3)
	f.unhide = card:Add(Widgets.Button(card, { text = L["SET_BOARD_UNHIDE"]:format(0), style = "text", width = 320,
		onClick = function() if ns.Board then ns.Board:UnhideAll() end View:Refresh() end }), 10)
	f.unhide:Hide()
	-- the pause of the guild sync (SPEC-02 §4.8, always on): when it waits, and a line while it pauses now
	f.syncPauseLine = card:Add(text(card, "Small", "text-3"), 14)
	return card
end

local function buildBackup(f, page)
	local card = stackCard(page)
	f.backupTitle = title(card, L["SET_BACKUP_TITLE"], "backup")
	f.backupText = card:Add(text(card, "Body", "text-2"), 8)
	f.backupText:SetText(L["SET_BACKUP_TEXT"])
	f.backupWarning = card:Add(text(card, "Small", "warn"), 8)
	f.backupWarning:SetText(L["BACKUP_WARNING"])
	f.backupExport = card:Add(Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_BACKUP_EXPORT"), text = L["SET_BACKUP_EXPORT"], style = "tonal", width = 140,
		onClick = function() if ns.BackupBox then ns.BackupBox:OpenExport() end end }), 14)
	f.backupImport = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SET_BACKUP_IMPORT"), text = L["SET_BACKUP_IMPORT"], style = "outlined", width = 140,
		onClick = function() if ns.BackupBox then ns.BackupBox:OpenImport() end end })
	f.backupImport:SetPoint("LEFT", f.backupExport, "RIGHT", 12, 0)
	f.backupNote = card:Add(text(card, "Small", "text-2"), 8)
	return card
end

-- The Settings page: the cards on a page that scrolls with the wheel.
local function buildSettingsPage(holder, f)
	f.checks, f.columnChecks, f.sizes, f.restore = {}, {}, {}, {}
	local scroll, page = View.ScrollPage(holder, f, "pageHeight", function() if f.cards then layout(f) end end)
	f.scroll, f.page = scroll, page
	f.cards = { buildLook(f, page), buildContacts(f, page), buildMain(f, page), buildAbsence(f, page), buildNotices(f, page), buildWords(f, page), buildColumns(f, page),
		buildData(f, page), buildBackup(f, page) }
	f.lookCard, f.contactsCard, f.mainCard = f.cards[1], f.cards[2], f.cards[3]
	f.backupCard = f.cards[#f.cards]
end

-- The parts a page of another file builds its cards with (UI/CommunitySettings.lua).
View.StackCard, View.CardTitle, View.CardText, View.SwitchRow = stackCard, title, text, switchRow

View.pages[1] = { id = "settings", label = L["SET_PAGE_GENERAL"], order = 10, build = buildSettingsPage, guildless = true }

-- Another page beside Settings (M6.15: Info). def = { label, order, build(frame, f) }: build draws into `frame` (the area
-- under the selector) and may keep fields on `f` (the outer frame). Pages are added while the files load; one with
-- `visible()` shows only while it says true (a page of a feature that has a switch). Without a guild (the guild-less
-- home, SPEC-25 §9.1) only a page with `guildless = true` shows.
function View.AddPage(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	for _, p in ipairs(View.pages) do if p.id == id then return false end end
	View.pages[#View.pages + 1] = { id = id, label = def.label or id, order = def.order or 100, build = def.build,
		visible = def.visible, guildless = def.guildless }
	table.sort(View.pages, function(a, b) return a.order < b.order end)
	return true
end

local function there(p)
	if guildless() and not p.guildless then return false end
	return p.visible == nil or p.visible() == true
end

-- The pages that show now.
function View.Pages()
	local list = {}
	for _, p in ipairs(View.pages) do if there(p) then list[#list + 1] = p end end
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Build: the frame (the page selector and the pages)
---------------------------------------------------------------------------------------------------------------------
-- Shows page `id` of frame `f` (built the first time it is shown).
function View:ShowPage(f, id)
	local def
	for _, p in ipairs(View.pages) do if p.id == id and there(p) then def = p end end
	if not def then return false end
	f.pageId = id
	for pid, holder in pairs(f.holders) do holder:SetShown(pid == id) end
	if not f.holders[id] then
		local holder = CreateFrame("Frame", nil, f)
		holder:SetPoint("TOPLEFT", f, "TOPLEFT", 0, f.pager and -View.PAGER_HEIGHT or 0)
		holder:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		f.holders[id] = holder
		def.build(holder, f)
	end
	if f.pager then f.pager:Select(id) end
	if f == View.frame and ns.Shell then ns.Shell:PageShown("settings", id) end   -- the panel's row of tabs follows
	return true
end

-- opts.pager = false: no selector (the panel's view: its pages are tabs of the shell's row, M13.7); the canvas of the
-- game's Settings window keeps it.
function View.Build(parent, opts)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints(parent)
	f.holders = {}
	local shown = View.Pages()
	if #shown > 1 and not (opts and opts.pager == false) then
		local items = {}
		for i, p in ipairs(shown) do items[i] = { id = p.id, text = p.label } end
		f.pager = Widgets.Segmented(f, items, function(id) View:ShowPage(f, id) end)
		f.pager:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	end
	View:ShowPage(f, "settings")
	f.Refresh = refresh
	f:SetScript("OnShow", function() refresh(f) end)
	View.instances[#View.instances + 1] = f
	refresh(f)
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- The view of the panel and the panel of the game's Settings window
---------------------------------------------------------------------------------------------------------------------
if ns.Shell then
	ns.Shell:RegisterView("settings", { label = L["VIEW_SETTINGS"], order = 90, guildless = true,
		build = function(f) View.frame = View.Build(f, { pager = false }) end,
		pages = function()
			local list = {}
			for i, p in ipairs(View.Pages()) do list[i] = { id = p.id, label = p.label } end
			return list
		end,
		page = function() return View.frame and View.frame.pageId or "settings" end,
		showPage = function(id) if View.frame then View:ShowPage(View.frame, id) end end })
end

-- The canvas of the game's Settings window: the same page, built the first time the panel is shown. Blizzard sizes a
-- canvas itself; the page fills it, on the theme's background (the window around it stays Blizzard's).
local function makePanelFrame()
	local panel = CreateFrame("Frame", View.PANEL_FRAME, UIParent)
	panel:Hide()
	panel.fill = panel:CreateTexture(nil, "BACKGROUND")
	panel.fill:SetAllPoints(panel)
	Theme.Fill(panel.fill, "bg")
	local title = Widgets.Text(panel, "DisplaySmall", "accent-text", "LEFT")
	title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -14)
	title:SetText(L["ADDON_TITLE"])
	local body = CreateFrame("Frame", nil, panel)
	body:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -44)
	body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 8)
	panel:SetScript("OnShow", function() if not View.panelFrame then View.panelFrame = View.Build(body) end end)
	panel.default = function() end   -- the "Defaults" button of the Settings window: Accord's options apply as they change
	return panel
end

function View.RegisterPanel()
	return Model().RegisterPanel(makePanelFrame)
end

if ns.addon then
	ns.addon.SettingsView = View
	if ns.Bus then
		ns.Bus:On("FEATURE_CHANGED", function(id) if id == "battleTag" then View:Refresh() end end)
		ns.Bus:On("SETTINGS_CHANGED", function() View:Refresh() end)
		ns.Bus:On("CHATWORDS_CHANGED", function() View:Refresh() end)
		ns.Bus:On("SYNC_PAUSED", function() View:Refresh() end)   -- the line of the Saved data card (SPEC-02 §4.8)
		ns.Bus:On("ROLE_CHANGED", function() View:Refresh() end)
		ns.Bus:On("GUILD_CHANGED", function() View:Refresh() end)
		ns.Bus:On("DEMO_CHANGED", function() View:Refresh() end)
		ns.Bus:On("STORE_CHANGED", function(set) if set == "absence" then View:Refresh() end end)
	end
	if ns.OnEnable then ns.OnEnable(function() View.RegisterPanel() end) end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("absence", function() if ns.SettingsView then ns.SettingsView:ShowAbsence() end end)
ns.Pages.Register("backup", function()
	if ns.SettingsView and ns.SettingsView.ShowBackup then ns.SettingsView:ShowBackup() end
end)
