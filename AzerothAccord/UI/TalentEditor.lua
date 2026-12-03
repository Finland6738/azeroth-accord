-- TalentEditor: the officers' editor of a talent build on the Talent trees page (M18.9; SPEC-24 §4.2, §5.2, §6;
-- ui-style §9). Lua 5.1.
--
-- New and Edit of the page open one window with the class's three trees drawn like the game's (UI/TalentTree.lua, game
-- style) in edit mode: a click adds a rank, a right click removes one, with Shift all of them. The game's rules apply
-- while clicking (Data/TalentCode.lua CanAdd / CanRemove): 5 points per row in the same tree before the next row, the
-- required talent at its highest rank, at most Available points, no rank off a talent another one needs. A click the
-- rules refuse changes nothing and the line under the bar says why for two seconds.
-- Above the trees: the title, the content (Raid, PvP, Questing; fixed in Edit, BLD-03; an old Dungeons build keeps its
-- content) and the spec; for Questing the level (10-60, never saved: Available = level - 9, SPEC-24 §4.2). Under them:
-- the bar Level / Available / Spent / Remaining, the note, the build code (it follows the clicks; a pasted Accord code,
-- or "Use my talents", draws its trees, with M15's warnings and "Save anyway"), and "Import from Wowhead": a link of the
-- site's talent calculator, read as text (Data/WowheadLink.lua), then the field is emptied. The link is never kept,
-- shown again or opened (SPEC-24 §6.2).
-- Save (the one filled button), Cancel (Confirm over changes), Save over it when another officer saved meanwhile,
-- Remove (Confirm) in Edit; never in combat. Nothing here buys, saves, loads or previews a talent (BKT-01, SPEC-19 §8.6).
--   Ed:OpenNew(), Ed:OpenEdit(id), Ed:Click(tree, position, "add" | "remove", all) -> changed, why
--   Ed:SetContext(ctx), Ed:SetSpec(spec), Ed:SetLevel(level), Ed:UseMine(), Ed:Import(text), Ed:Save(), Ed:Cancel(),
--   Ed:Remove(); Ed.dialog
local ADDON_NAME, ns = ...
ns = ns or {}
local Ed = {}
ns.TalentEditor, ns.modules = Ed, ns.modules or {}
ns.modules.TalentEditor = Ed

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, tostring, floor, max, min = ipairs, pairs, tostring, math.floor, math.max, math.min
local concat = table.concat

Ed.WIDTH, Ed.HEIGHT = 980, 720
Ed.PAD = 24
Ed.TOP = 118               -- the title and the row of the fields
Ed.FOOT = 96               -- the status line and the buttons
Ed.UNSPENT_W = 96         -- the box of "Unspent talents"
Ed.GAP = 12
Ed.WHEEL_STEP = 40
Ed.VIEW = Ed.HEIGHT - Ed.TOP - 12 - Ed.FOOT   -- the height of the scrolling page shown (#392: the trees fit it)
Ed.WHY_SECONDS = 2         -- a refused click says why this long
Ed.LEVEL_MIN, Ed.LEVEL_MAX = 10, 60
Ed.CONTEXTS = { "raid", "pvp", "level" }   -- new builds: no Dungeons (SPEC-24 §4.1)

local function B() return ns.Builds end
local function BS() return ns.BuildsShell end
local function TC() return ns.TalentCode end
local function BV() return ns.BuildsView end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end
local function className(cls) return ns.Roster and ns.Roster.ClassName(cls) or cls end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local WHY = { max = "BK_WHY_MAX", points = "BK_WHY_POINTS", row = "BK_WHY_ROW", req = "BK_WHY_REQ",
	needed = "BK_WHY_NEEDED", below = "BK_WHY_BELOW" }
local IMPORT = { link = "BK_IMPORT_ERR_LINK", shape = "BK_IMPORT_ERR_SHAPE", talents = "BK_IMPORT_ERR_TALENTS",
	rank = "BK_IMPORT_ERR_RANK", points = "BK_IMPORT_ERR_POINTS", mismatch = "BUILDS_ERR_MISMATCH" }

-- Why a click did nothing, in one line; nil when there is nothing to say (a right click on an empty talent).
function Ed.WhyText(why, mode, talent)
	if why == "row" and mode == "remove" then why = "below" end
	local key = WHY[why]
	if not key then return nil end
	if why == "row" then return L[key]:format((talent.row - 1) * TC().ROW_POINTS) end
	return L[key]
end

function Ed.ImportText(why)
	if why == "points" then return L[IMPORT.points]:format(TC().MAX_POINTS) end
	return L[IMPORT[why] or "BK_IMPORT_ERR_LINK"]
end

---------------------------------------------------------------------------------------------------------------------
-- The state of the window
---------------------------------------------------------------------------------------------------------------------
local function copyTrees(trees)
	local out = {}
	for t = 1, TC().TREES do
		out[t] = {}
		for pos, rank in pairs(trees and trees[t] or {}) do out[t][pos] = rank end
	end
	return out
end

-- Available points: level - 9 for Questing (the level chosen here, never saved), else 51.
function Ed.Available(d)
	if d.ctx == "level" then return d.level - TC().FIRST_LEVEL end
	return TC().MAX_POINTS
end

local function typed(d)
	return { cls = d.cls, spec = d.specId, ctx = d.ctx, title = d.titleBox:GetText() or "", note = d.edit:GetText() or "",
		code = d.code:GetText() or "" }
end

local function snapshot(d)
	local t = typed(d)
	return concat({ t.cls, t.spec, t.ctx, t.title, t.note, t.code }, "\001")
end

local function specChoices(cls)
	local out = {}
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do out[#out + 1] = { id = row.spec, text = ns.Specs.Name(row.spec) } end
	return out
end

local function contextChoices(ctx)
	local out = {}
	for _, c in ipairs(Ed.CONTEXTS) do out[#out + 1] = { id = c, text = BS().ContextName(c) } end
	if ctx == "dungeon" then out[#out + 1] = { id = "dungeon", text = BS().ContextName("dungeon") } end
	return out
end

local function levelChoices()
	local out = {}
	for lv = Ed.LEVEL_MAX, Ed.LEVEL_MIN, -1 do out[#out + 1] = { id = lv, text = tostring(lv) } end
	return out
end

local function setSpec(d, spec)
	d.specId = spec
	d.spec:Select(spec, true)
end

local function setClass(d, cls, spec)
	d.cls = cls
	d.shape = ns.TalentShape and ns.TalentShape.Of(cls) or nil
	d.spec:SetChoices(specChoices(cls))
	setSpec(d, spec or ns.Specs.Of(cls)[1].spec)
	d.className:SetText(className(cls))
end

-- The status line and the two buttons' labels, by what is asked.
local function paint(d)
	local armed = d.armed
	d.ok:SetLabel(L[armed == "warn" and "BUILDS_SAVE_ANYWAY" or (armed == "changed" and "BUILDS_SAVE_OVER" or "BUILDS_SAVE")])
	d.cancel:SetLabel(L[armed == "cancel" and "BUILDS_CONFIRM" or "BUILDS_CANCEL"])
	d.remove:SetLabel(L[armed == "remove" and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	if d.message then say(d.status, d.message, d.messageToken)
	elseif d.block then say(d.status, d.block, "warn")
	else say(d.status, L["BUILDS_EDIT_HINT"], "text-3") end
end

-- Why Save is off (owner, 2026-12-02: a build is saved with all its points spent): "unspent" and the points left, or
-- "over" and the points too many for the level (Questing); nil when it can be saved, or when the client gives no trees
-- to count on (a code alone is saved as before).
function Ed.SaveBlock(d)
	if not (d and d.shape and d.points) then return nil end
	local r = d.points.remaining
	if r > 0 then return "unspent", r end
	if r < 0 then return "over", -r end
	return nil
end

-- Save on or off, and the reason in the status line.
local function gate(d)
	local why, n = Ed.SaveBlock(d)
	d.block = why and L[why == "unspent" and "BK_SAVE_UNSPENT" or "BK_SAVE_OVER"]:format(n) or nil
	d.ok:SetEnabled(why == nil)
	paint(d)
end

local function disarm(d) d.armed, d.message = nil, nil end

-- The spec follows the tree with the most points until the officer chooses one (SPEC-24 §6.1).
local function followSpec(d, build)
	if d.specTouched or not build or build.cls ~= d.cls or build.total <= 0 then return end
	local best = 1
	for t = 2, TC().TREES do
		if (build.points[t] or 0) > (build.points[best] or 0) then best = t end
	end
	setSpec(d, ns.Specs.Of(d.cls)[best].spec)
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing the scrolling page: the trees, the bar, the reason, the note, the code, the link
---------------------------------------------------------------------------------------------------------------------
local function place(d, region, y, height)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -y)
	return y + height
end

function Ed:Layout()
	local d = self.dialog
	if not d then return end
	local width = Ed.WIDTH - 2 * Ed.PAD
	local y = 0
	local h = d.tree:Set(d.read, width, Ed.VIEW)
	d.tree:ClearAllPoints()
	d.tree:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, 0)
	y = y + h + (h > 0 and Ed.GAP or 0)
	-- without the trees: why, in M15's words
	local text, token = nil, nil
	if not (d.read and d.read.fits == "ok") then
		if d.read then text, token = BV().CodeText(d.read) else text, token = L["BK_EDIT_NO_TREES"], "text-2" end
	end
	d.info:SetShown(text ~= nil)
	if text then
		d.info:SetWidth(width)
		d.info:SetText(text)
		Theme.Text(d.info, token)
		y = place(d, d.info, y, max(30, d.info:GetStringHeight() or 0)) + Ed.GAP
	end
	-- the points: "Unspent talents" at the top right, as in the game's window (owner, 2026-12-02)
	local spent = d.read and d.read.build.total or 0
	local available = Ed.Available(d)
	local level = d.ctx == "level" and d.level or ns.TalentsView.MAX_LEVEL
	d.points = { level = level, available = available, spent = spent, remaining = available - spent }
	d.unspent.value:SetText(tostring(available - spent))
	Theme.Text(d.unspent.value, (available - spent) < 0 and "err" or ((available - spent) == 0 and "ok" or "accent-text"))
	gate(d)
	d.why:SetWidth(width)
	y = place(d, d.why, y, 16) + Ed.GAP
	-- the warnings of a pasted code (the clicks never break the rules)
	local warnings = BV().WarningText(d.read)
	d.warnings:SetShown(warnings ~= nil)
	if warnings then
		d.warnings:SetWidth(width)
		d.warnings:SetText(warnings)
		y = place(d, d.warnings, y, max(16, d.warnings:GetStringHeight() or 0)) + Ed.GAP
	end
	-- the note, then the code and the link side by side
	y = place(d, d.noteLabel, y, 18)
	d.field:SetSize(width, 72)
	y = place(d, d.field, y, 72) + 4
	d.count:ClearAllPoints()
	d.count:SetPoint("TOPRIGHT", d.field, "BOTTOMRIGHT", 0, -4)
	y = y + 18 + Ed.GAP
	local half = floor((width - Ed.GAP * 2) / 2)
	d.codeLabel:ClearAllPoints()
	d.codeLabel:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -y)
	d.linkLabel:ClearAllPoints()
	d.linkLabel:SetPoint("TOPLEFT", d.page, "TOPLEFT", half + Ed.GAP * 2, -y)
	y = y + 18
	d.code:SetWidth(half)
	d.code:ClearAllPoints()
	d.code:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -y)
	d.link:SetWidth(half - (d.import:GetWidth() or 0) - 8)
	d.link:ClearAllPoints()
	d.link:SetPoint("TOPLEFT", d.page, "TOPLEFT", half + Ed.GAP * 2, -y)
	d.import:ClearAllPoints()
	d.import:SetPoint("LEFT", d.link, "RIGHT", 8, 0)
	y = y + (d.code:GetHeight() or 36) + 4
	d.mine:ClearAllPoints()
	d.mine:SetPoint("TOPLEFT", d.page, "TOPLEFT", -8, -y)
	d.linkNote:ClearAllPoints()
	d.linkNote:SetPoint("TOPLEFT", d.page, "TOPLEFT", half + Ed.GAP * 2, -y - 4)
	d.linkNote:SetWidth(half)
	y = y + max(36, (d.linkNote:GetStringHeight() or 0) + 8) + Ed.GAP
	d.never:SetWidth(width)
	y = place(d, d.never, y, 16)
	d.scroll.height = y
	d.page:SetSize(width, max(1, y))
	if d.scroll.UpdateScrollChildRect then d.scroll:UpdateScrollChildRect() end
	local range = max(0, y - Ed.VIEW)
	if (d.scroll:GetVerticalScroll() or 0) > range then d.scroll:SetVerticalScroll(range) end
	d.bar2:Paint(Ed.VIEW)
	-- the level, for Questing only
	d.levelLabel:SetShown(d.ctx == "level")
	d.levelSel:SetShown(d.ctx == "level")
	Ed.drawn = (Ed.drawn or 0) + 1
end

-- The code field changed (typed, pasted, a click, Use my talents, an import): the trees follow it.
function Ed:CodeChanged()
	local d = self.dialog
	if not d or d.writing or d.loading then return end
	local text = d.code:GetText() or ""
	local read, why = nil, nil
	if text:match("%S") then read, why = B().Read(text) end
	if read then
		local build = read.build
		if not self.editing and build.cls ~= d.cls then
			setClass(d, build.cls)
			d.specTouched = false
		end
		followSpec(d, build)
	end
	if read and read.fits == "ok" and read.build.cls == d.cls then
		d.trees = copyTrees(read.build.trees)
	elseif not read then
		d.trees = copyTrees(nil)
	end
	d.read = read or self:Empty()
	self:Fields()
	if not read and text:match("%S") then
		-- not a code Accord reads: say why, and the trees stay empty
		d.message, d.messageToken = BV().CodeText(nil, why), "err"
		paint(d)
	end
	self:Layout()
end

-- The read of an empty build of the class (the trees with no rank), or nil when the client gives no trees.
function Ed:Empty()
	local d = self.dialog
	if not (d and d.shape) then return nil end
	local code = TC().Encode(d.cls, d.shape.print, copyTrees(nil))
	return code and B().Read(code) or nil
end

-- Writes the ranks of the clicks into the code field, without reading it back.
local function writeCode(self, d)
	local code = d.shape and TC().Encode(d.cls, d.shape.print, d.trees) or nil
	if not code then return end
	d.writing = true
	d.code:SetText(code)
	d.writing = nil
	d.read = B().Read(code)
	followSpec(d, d.read and d.read.build)
	self:Fields()
	self:Layout()
end

function Ed:Fields()
	local d = self.dialog
	if not d or d.loading then return end
	disarm(d)
	paint(d)
end

local function sayWhy(d, text)
	d.whyCount = (d.whyCount or 0) + 1
	local n = d.whyCount
	say(d.why, text or "", "warn")
	if text and ns.Compat.After then
		ns.Compat.After(Ed.WHY_SECONDS, function()
			if d.whyCount == n then say(d.why, "", "warn") end
		end)
	end
end

-- One click on a talent. Returns the ranks changed (0 when the rules refused it) and why.
function Ed:Click(t, pos, mode, all)
	local d = self.dialog
	if not (d and d.shape and d.read and d.read.fits == "ok") then return 0, "trees" end
	local n, why
	if mode == "remove" then n, why = TC().Remove(d.trees, d.shape, t, pos, all)
	else n, why = TC().Add(d.trees, d.shape, t, pos, Ed.Available(d), all) end
	if n == 0 then
		sayWhy(d, Ed.WhyText(why, mode, d.shape.trees[t][pos]))
		return 0, why
	end
	sayWhy(d, nil)
	writeCode(self, d)
	return n
end

function Ed:SetContext(ctx)
	local d = self.dialog
	if not d then return false end
	d.ctx = ctx
	d.context:Select(ctx, true)
	self:Fields()
	self:Layout()
	return true
end

function Ed:SetSpec(spec)
	local d = self.dialog
	if not d then return false end
	setSpec(d, spec)
	d.specTouched = true
	self:Fields()
	return true
end

-- The level of a Questing build, 10-60: only for Available while clicking, never saved (SPEC-24 §4.2).
function Ed:SetLevel(level)
	local d = self.dialog
	if not d then return false end
	d.level = max(Ed.LEVEL_MIN, min(Ed.LEVEL_MAX, floor(tonumber(level) or Ed.LEVEL_MAX)))
	d.levelSel:Select(d.level, true)
	self:Layout()
	return true
end

-- "Use my talents": the code of the character's talents, read only.
function Ed:UseMine()
	local d = self.dialog
	if not d then return nil end
	local trees, shape = nil, nil
	if ns.TalentShape then trees, shape = ns.TalentShape.Mine() end
	local code = trees and TC().Encode(shape.cls, shape.print, trees) or nil
	if not code then
		d.message, d.messageToken = L["BUILDS_NO_MINE"], "err"
		paint(d)
		return nil
	end
	if self.editing and shape.cls ~= d.cls then
		d.message, d.messageToken = BV().ErrorText("mismatch"), "err"
		paint(d)
		return nil
	end
	d.code:SetText(code)
	return code
end

-- "Import from Wowhead": the link read as text into an Accord code. The field is emptied whatever the result, so the
-- link is never shown again; nothing keeps it (SPEC-24 §6.2). Returns the code, or nil and why.
function Ed:Import(text)
	local d = self.dialog
	if not d then return nil, "off" end
	text = text or d.link:GetText() or ""
	d.link:SetText("")
	local result, why = ns.WowheadLink.Import(text)
	text = nil
	if result and self.editing and result.cls ~= d.cls then result, why = nil, "mismatch" end
	if not result then
		say(d.linkNote, Ed.ImportText(why), "err")
		self:Layout()
		return nil, why
	end
	local lines = { L["BK_IMPORT_DONE"]:format(className(result.cls), TC().Points(result.read.build)) }
	if result.skipped then lines[#lines + 1] = L["BK_IMPORT_SKIPPED"] end
	say(d.linkNote, concat(lines, "\n"), "text-2")
	d.code:SetText(result.code)
	return result.code
end

---------------------------------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------------------------------
local function noteCount(d)
	local body = ns.News.CleanBody(d.edit:GetText() or "")
	local n = 1
	for _ in body:gmatch("\n") do n = n + 1 end
	say(d.count, L["BUILDS_COUNT"]:format(#body, B().NOTE_MAX, n, B().LINES_MAX),
		(#body > B().NOTE_MAX or n > B().LINES_MAX) and "err" or "text-3")
end

local function build()
	local d = Widgets.Dialog(UIParent, "AzerothAccordTalentEditor", { width = Ed.WIDTH, height = Ed.HEIGHT })
	local card, pad = d.card, Ed.PAD
	d:SetTitle("")
	d.className = Widgets.Text(card, "Body", "text-2", "RIGHT")
	d.className:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -pad - 6)
	local function label(text, x, y, parent)
		local fs = Widgets.Text(parent or card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", parent or card, "TOPLEFT", x, -y)
		fs:SetText(text)
		return fs
	end
	-- the row of the fields
	label(L["BUILDS_FIELD_TITLE"], pad, 64)
	d.titleBox = Widgets.EditBox(card, { width = 320, dense = true, maxBytes = B().TITLE_MAX,
		onChange = function() Ed:Fields() end })
	d.titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -82)
	label(L["BK_FIELD_CONTENT"], pad + 336, 64)
	d.context = Widgets.Select(card, { width = 168, onSelect = function(ctx) Ed:SetContext(ctx) end })
	d.context:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 336, -84)
	label(L["BUILDS_FIELD_SPEC"], pad + 520, 64)
	d.spec = Widgets.Select(card, { width = 168, onSelect = function(spec) Ed:SetSpec(spec) end })
	d.spec:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 520, -84)
	d.levelLabel = label(L["BK_LEVEL"], pad + 704, 64)
	d.levelSel = Widgets.Select(card, { width = 112, onSelect = function(lv) Ed:SetLevel(lv) end })
	d.levelSel:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 704, -84)
	d.levelSel:SetChoices(levelChoices())
	-- "Unspent talents": the points left, at the top right as in the game's talent window (owner, 2026-12-02)
	d.unspent = CreateFrame("Frame", nil, card)
	d.unspent:SetSize(Ed.UNSPENT_W, 36)
	d.unspent:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -78)
	d.unspent.parts = Theme.Panel(d.unspent, { radius = "small", fill = "surface-2", border = "border-strong" })
	d.unspent.value = Widgets.Text(d.unspent, "H2", "accent-text", "CENTER")
	d.unspent.value:SetPoint("CENTER", d.unspent, "CENTER", 0, 0)
	d.unspent.label = Widgets.Text(card, "label-medium", "text-2", "RIGHT")
	d.unspent.label:SetPoint("BOTTOMRIGHT", d.unspent, "TOPRIGHT", 0, 4)
	d.unspent.label:SetText(L["BK_UNSPENT"])

	-- the scrolling page
	d.scroll = CreateFrame("ScrollFrame", nil, card)
	d.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -Ed.TOP - 12)
	d.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT)
	d.page = CreateFrame("Frame", nil, d.scroll)
	d.page:SetSize(Ed.WIDTH - 2 * pad, 1)
	d.scroll:SetScrollChild(d.page)
	d.scroll:EnableMouseWheel(true)
	d.scroll.height = 0
	d.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - Ed.VIEW)
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * Ed.WHEEL_STEP)))
		d.bar2:Paint()
	end)
	-- a visible scroll bar beside the page (#392: the lower rows were reached with the wheel only)
	d.bar2 = Widgets.ScrollBar(card, function()
		return floor(d.scroll.height or 0), Ed.VIEW, floor(d.scroll:GetVerticalScroll() or 0)
	end, function(to)
		d.scroll:SetVerticalScroll(to)
		d.bar2:Paint()
	end)
	d.bar2:SetPoint("TOPLEFT", d.scroll, "TOPRIGHT", 6, 0)
	d.bar2:SetHeight(Ed.VIEW)
	d.tree = ns.TalentTree.New(d.page, { game = true, onCell = function(t, pos, mode, all) Ed:Click(t, pos, mode, all) end })
	d.info = Widgets.Text(d.page, "Body", "text-2", "LEFT")
	d.info:SetWordWrap(true)
	d.why = Widgets.Text(d.page, "body-small", "warn", "LEFT")
	d.warnings = Widgets.Text(d.page, "body-small", "warn", "LEFT")
	d.warnings:SetWordWrap(true)
	d.noteLabel = Widgets.Text(d.page, "Small", "text-2", "LEFT")
	d.noteLabel:SetText(L["BUILDS_FIELD_NOTE"])
	d.field = Widgets.TextArea(d.page)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(B().NOTE_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function()
		noteCount(d)
		Ed:Fields()
	end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.count = Widgets.Text(d.page, "Small", "text-3", "RIGHT")
	d.codeLabel = Widgets.Text(d.page, "Small", "text-2", "LEFT")
	d.codeLabel:SetText(L["BUILDS_FIELD_CODE"])
	d.code = Widgets.EditBox(d.page, { width = 400, dense = true, placeholder = L["BUILDS_PASTE_HINT"],
		onChange = function() Ed:CodeChanged() end })
	d.mine = Widgets.Button(d.page, { icon = ns.Assets.ActionIcon("BUILDS_USE_MINE"), text = L["BUILDS_USE_MINE"],
		style = "text", dense = true, onClick = function() Ed:UseMine() end })
	d.linkLabel = Widgets.Text(d.page, "Small", "text-2", "LEFT")
	d.linkLabel:SetText(L["BK_IMPORT_FIELD"])
	d.link = Widgets.EditBox(d.page, { width = 300, dense = true, placeholder = L["BK_IMPORT_HINT"] })
	d.import = Widgets.Button(d.page, { text = L["BK_IMPORT"], style = "tonal", dense = true, icon = ns.Assets.ActionIcon("BK_IMPORT"),
		onClick = function() Ed:Import() end })
	d.linkNote = Widgets.Text(d.page, "body-small", "text-3", "LEFT")
	d.linkNote:SetWordWrap(true)
	d.never = Widgets.Text(d.page, "body-small", "text-3", "LEFT")
	d.never:SetText(L["BUILDS_NEVER_APPLIED"])

	-- the foot
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, 72)
	d.status:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { confirm = true, icon = ns.Assets.ActionIcon("BUILDS_SAVE"), text = L["BUILDS_SAVE"], style = "filled",
		onClick = function() Ed:Save() end })
	d.cancel = Widgets.Button(card, { confirm = true, text = L["BUILDS_CANCEL"], style = "outlined", onClick = function() Ed:Cancel() end })
	d.remove = Widgets.Button(card, { confirm = true, text = L["BUILDS_REMOVE"], style = "outlined", onClick = function() Ed:Remove() end })
	d.remove:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, pad)
	d:SetActions({ d.cancel, d.ok })
	d.scroll.onReveal = function() d.bar2:Paint() end
	Widgets.FormKeys({ d.titleBox, d.edit, d.code, d.link }, d.ok)
	Widgets.DefaultButton(d.link, d.import)   -- Enter on the address imports it, as before
	return d
end

local function open(self, rec)
	local M = B()
	if not (M and M.Enabled() and officer()) then return nil end
	if ns.Compat.InCombat() then
		if ns.addon then ns.addon:Print(L["BUILDS_COMBAT"]) end
		return nil
	end
	if not self.dialog then self.dialog = build() end
	local d = self.dialog
	local p = BS():Pick()
	d.loading = true
	self.editing = rec and rec.id or nil
	d.baseRev = rec and rec.rev or nil
	disarm(d)
	d.title:SetText(L[rec and "BUILDS_EDIT_TITLE" or "BUILDS_NEW_TITLE"])
	setClass(d, rec and rec.cls or p.cls, rec and rec.spec or p.spec)
	d.specTouched = rec ~= nil
	d.ctx = rec and rec.ctx or (p.ctx == "dungeon" and "raid" or p.ctx)
	d.context:SetChoices(contextChoices(d.ctx))
	d.context:Select(d.ctx, true)
	d.context:SetEnabled(rec == nil)      -- a build keeps its content (BLD-03)
	d.remove:SetShown(rec ~= nil)
	d.titleBox:SetText(rec and rec.title or "")
	d.edit:SetText(rec and rec.note or "")
	d.link:SetText("")
	say(d.linkNote, L["BK_IMPORT_NOTE"], "text-3")
	say(d.why, "", "warn")
	d.trees = copyTrees(nil)
	d.code:SetText(rec and rec.code or "")
	local read = rec and B().Read(rec.code) or nil
	if read and read.fits == "ok" then d.trees = copyTrees(read.build.trees) end
	d.read = read or self:Empty()
	if not rec then
		-- a new build starts with no ranks: its code is the empty build of the class
		local empty = d.read and d.read.build.code
		if empty then d.code:SetText(empty) end
	end
	-- Questing: the level the points need (the level is not saved, SPEC-24 §4.2)
	local spent = d.read and d.read.build.total or 0
	d.level = d.ctx == "level" and max(Ed.LEVEL_MIN, min(Ed.LEVEL_MAX, spent + TC().FIRST_LEVEL)) or Ed.LEVEL_MAX
	d.levelSel:Select(d.level, true)
	noteCount(d)
	d.loading = nil
	d.initial = snapshot(d)
	paint(d)
	d:Open()
	self:Layout()
	d.scroll:SetVerticalScroll(0)
	return d
end

function Ed:OpenNew() return open(self, nil) end

function Ed:OpenEdit(id)
	local rec = id and B() and B():Get(id)
	if not rec then return nil end
	return open(self, rec)
end

-- Writes what the window says. Returns the record, or false and why ("warnings": asked once more).
function Ed:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local blocked = Ed.SaveBlock(d)
	if blocked then
		gate(d)
		return false, blocked
	end
	if d.armed ~= "warn" and d.armed ~= "changed" and BV().WarningText(d.read) then
		d.armed, d.message, d.messageToken = "warn", L["BUILDS_WARN_ASK"], "warn"
		paint(d)
		return false, "warnings"
	end
	local rec, why, author = B():Save(self.editing, typed(d), d.baseRev)
	if not rec then
		if why == "changed" then
			local held = B():Get(self.editing)
			d.baseRev = held and held.rev
			d.armed, d.message, d.messageToken = "changed", L["BUILDS_CHANGED_BY"]:format(nameOf(author)), "warn"
		else
			d.armed, d.message, d.messageToken = nil, BV().ErrorText(why), "err"
		end
		paint(d)
		return false, why
	end
	self.editing = nil
	d:Close()
	-- the page shows the build written
	BS():SetAll(rec.cls, rec.ctx, rec.spec)
	if ns.TalentsView then ns.TalentsView:Choose(rec.id) end
	return rec
end

-- "Cancel": over changes the first click asks. Returns true when the window closed.
function Ed:Cancel()
	local d = self.dialog
	if not d then return true end
	if d.armed ~= "cancel" and snapshot(d) ~= d.initial then
		d.armed, d.message, d.messageToken = "cancel", L["BUILDS_CANCEL_ASK"], "warn"
		paint(d)
		return false
	end
	disarm(d)
	self.editing = nil
	d:Close()
	return true
end

-- "Remove" (Edit only): the first click asks. Returns the record removed, or false and why.
function Ed:Remove()
	local d = self.dialog
	if not (d and self.editing) then return false, "missing" end
	if d.armed ~= "remove" then
		d.armed, d.message, d.messageToken = "remove", L["BK_REMOVE_ASK"], "warn"
		paint(d)
		return false, "confirm"
	end
	local rec, why = B():Remove(self.editing)
	if not rec then
		d.armed, d.message, d.messageToken = nil, BV().ErrorText(why), "err"
		paint(d)
		return false, why
	end
	self.editing = nil
	d:Close()
	return rec
end

if ns.addon then
	ns.addon.TalentEditor = Ed
	if ns.Bus then
		ns.Bus:On("ROLE_CHANGED", function()
			if Ed.dialog and not officer() then Ed.dialog:Close() end
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			Ed.editing = nil
			if Ed.dialog then Ed.dialog:Close() end
		end)
	end
end
