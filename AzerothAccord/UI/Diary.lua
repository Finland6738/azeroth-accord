-- DiaryView: "Diary", a page of the Personal destination (M19.13; SPEC-23 §2.10; SPEC-10 Q189, Q200; ui-style §9.9,
-- §9.11). Lua 5.1.
-- A side menu with the characters of the account (All characters first, then the logged-in one and the others), and a card
-- beside it: chips by kind (All, Levels, Raid bosses, Epic items, Professions, Exalted), the line "The diary starts on
-- <date>", and a table of the entries from the newest: the kind's icon and the text, the character (with All characters)
-- and the age ("3 days ago", the date in the tooltip). The search filters by text. A hidden character is not there.
-- Everything here stays on this computer (SPEC-23 PER-01); the demo shows invented entries (PER-08).
--   View.EntryText(e), .TipLines(e, t)
--   View:SetChar(id), :SetKind(id), :SetSearch(text), :Rows(), :Open(guid)
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.DiaryView, ns.modules = View, ns.modules or {}
ns.modules.DiaryView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, max, lower = type, ipairs, tostring, math.max, string.lower

View.ROW_HEIGHT = 32
View.BAR_HEIGHT = 40
View.SINCE_HEIGHT = 24
View.FOOT_HEIGHT = 24
View.MENU_GAP = 12
View.CARD_PAD = 14
View.NARROW_WIDTH = 700
View.ALL = "all"
View.ICON = "history"
-- the icon of each kind (docs/specs/ui-icons.md, prefix `diary`): the same as the same thing elsewhere
View.KIND_ICON = { levelup = "trending_up", boss = "dragon", epic = "diamond", profmax = "construction",
	exalted = "military_tech" }
View.KIND_LABEL = { all = "DIARY_KIND_ALL", levelup = "DIARY_KIND_LEVELUP", boss = "DIARY_KIND_BOSS",
	epic = "DIARY_KIND_EPIC", profmax = "DIARY_KIND_PROFMAX", exalted = "DIARY_KIND_EXALTED" }

View.char = View.ALL
View.kind = View.ALL
View.search = ""

local function D() return ns.Diary end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- The item of an entry: its link when the client knows it (asked for otherwise), else "Item 19019".
local function itemText(id)
	local info = ns.Compat.Item.Info(id)
	if info and info.link then return info.link end
	if info and info.name then return "[" .. escape(info.name) .. "]" end
	ns.Compat.Item.Request(id)
	return L["DIARY_ITEM"]:format(id or 0)
end

function View.EntryText(e)
	if type(e) ~= "table" then return "" end
	if e.k == "levelup" then return L["DIARY_LEVELUP"]:format(e.v or 0) end
	if e.k == "boss" then
		local name = e.n and escape(e.n) or L["DIARY_BOSS_UNKNOWN"]:format(e.v or 0)
		if e.x then return L["DIARY_BOSS_IN"]:format(name, escape(e.x)) end
		return L["DIARY_BOSS"]:format(name)
	end
	if e.k == "epic" then return L["DIARY_EPIC"]:format(itemText(e.v)) end
	if e.k == "profmax" then
		return L["DIARY_PROFMAX"]:format(e.n and escape(e.n) or L["DIARY_PROF_UNKNOWN"], e.r or D().PROF_MAX)
	end
	if e.k == "exalted" then return L["DIARY_EXALTED"]:format(e.n and escape(e.n) or L["DIARY_FACTION_UNKNOWN"]:format(e.v or 0)) end
	return ""
end

local function iconText(k) return ns.Assets.SurfaceIconText(View.KIND_ICON[k] or View.ICON, 16) end

local function ageText(e, t) return ns.Provenance.AgeText(max(0, (t or now()) - (e.at or 0))) end

function View.TipLines(e, t)
	local out = { View.EntryText(e) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(L["DIARY_TIP_WHEN"]:format(ns.Dates.Time(e.at or 0), ageText(e, t)))
	local zone = ns.Dates.RealmTip(e.at or 0)
	if zone then add(zone, "text-3") end
	if e.char then add(L["DIARY_TIP_CHAR"]:format(escape(e.char))) end
	add(L[View.KIND_LABEL[e.k] or "DIARY_KIND_ALL"], "text-3")
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

function View:Changed()
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

function View:SetChar(id)
	self.char = id or View.ALL
	self:Redraw()
end

function View:SetKind(id)
	self.kind = (id and (id == View.ALL or D().KIND[id])) and id or View.ALL
	self:Redraw()
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

-- The characters of the side menu: the visible ones of the registry (the demo's invented ones in the demo).
function View:Chars()
	if demo() then return ns.MyCharacters and ns.MyCharacters:Rows() or {} end
	return ns.Characters and ns.Characters:List() or {}
end

function View:Rows()
	if not (D() and (D().Enabled() or demo())) then return {} end
	local guid = self.char ~= View.ALL and self.char or nil
	local list = D():Entries({ guid = guid, kind = self.kind ~= View.ALL and self.kind or nil })
	local needle = Fold(self.search or "")
	if needle == "" then return list end
	local out = {}
	for _, e in ipairs(list) do
		if Fold(View.EntryText(e)):find(needle, 1, true) or Fold(e.char or ""):find(needle, 1, true) then out[#out + 1] = e end
	end
	return out
end

-- Opens the page, on one character when given.
function View:Open(guid)
	if not (D() and D().Enabled() and ns.Shell) then return false end
	if guid then self.char = guid end
	local shown = ns.Shell:OpenView("diary") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("entry", "DIARY_COL_ENTRY", { flex = 1,
			text = function(r) return iconText(r.k) .. "  " .. View.EntryText(r) end,
			value = function(r) return lower(View.EntryText(r)) end, token = function() return "text-1" end }),
		col("char", "DIARY_COL_CHAR", { width = 200, text = function(r) return escape(r.char or "") end,
			value = function(r) return lower(r.char or "") end,
			render = function(cell, r)
				cell:SetText(escape(r.char or ""))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("age", "DIARY_COL_AGE", { width = 130, text = function(r) return ageText(r) end, value = function(r) return r.at end,
			token = function() return "text-2" end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

local function classRGB(cls)
	local c = RAID_CLASS_COLORS and cls and RAID_CLASS_COLORS[cls]
	if type(c) == "table" and c.r then return { c.r, c.g, c.b } end
	return nil
end

function View.build(f)
	View.frame = f
	f.chars = Widgets.SideMenu(f, function(id) View:SetChar(id) end, { scroll = true })
	f.chars:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.chars:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.chars, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	local body = CreateFrame("Frame", nil, f.card)
	body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
	body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
	f.body = body
	f.kinds = Widgets.ChipRow(body, function(id) View:SetKind(id) end)
	f.kinds:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
	f.kinds:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
	f.since = Widgets.Text(body, "Body", "text-2", "LEFT")
	f.since:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -View.BAR_HEIGHT - 4)
	f.since:SetPoint("RIGHT", body, "RIGHT", -4, 0)
	f.since:SetWordWrap(false)
	f.table = Widgets.DataTable(body, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.diary", sort = { id = "age", desc = true }, rowSetup = setupRow })
	f.table:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -View.BAR_HEIGHT - View.SINCE_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.foot = Widgets.Text(body, "Body", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, 4)
	f.foot:SetPoint("RIGHT", body, "RIGHT", -4, 0)
	f.foot:SetWordWrap(false)
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords(View.ICON))
	f.emptyIcon:SetPoint("TOP", body, "TOP", 0, -View.BAR_HEIGHT - View.SINCE_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f:HookScript("OnSizeChanged", function() View.Layout(f) end)
end

-- The field of the characters, made the first time a page is narrow (issue #755, step 4).
local function pickOf(f)
	if not f.pick then
		f.pick = Widgets.ListPick(f.card, function(id) View:SetChar(id) end)
		f.pick:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
		f.pick:Follow(f.chars)
	end
	return f.pick
end

-- A narrow page (the guild window, or under 700 points) has the characters in a field in the first row of the card, and the
-- card takes the whole page. Anchors only when the form changes.
function View.Layout(f)
	local width = f:GetWidth() or 0
	local content = ns.Shell and ns.Shell.content
	local narrow = ((content and content.mode == "tab") or (width > 0 and width < View.NARROW_WIDTH)) and true or false
	-- with the pages at the side the characters are rows of the menu of pages (#879): no menu and no field of its own
	local side = ns.Shell ~= nil and ns.Shell.MenuAtSide() or false
	local own = narrow and not side   -- the field of the characters takes the first row of the card
	local bare = narrow or side
	local form = (own and "field" or "") .. (bare and "bare" or "menu")
	if f.form == form then return end
	f.form = form
	f.chars:SetShown(not bare)
	if own then pickOf(f):Show() elseif f.pick then f.pick:Hide() end
	f.card:ClearAllPoints()
	f.card:SetPoint("TOPLEFT", bare and f or f.chars, bare and "TOPLEFT" or "TOPRIGHT", bare and 0 or View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.body:ClearAllPoints()
	f.body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD - (own and Widgets.PICK_ROW or 0))
	f.body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
end

-- The rows of the menu of the characters: All characters, then each visible character in its class colour; the one open.
-- With the pages at the side they are the rows of the menu of pages (issue #879; Shell:RegisterView `sections`).
function View:Items()
	local chars, known = self:Chars(), { [View.ALL] = true }
	local items = { { id = View.ALL, text = L["DIARY_ALL"], icon = "group" } }
	for _, c in ipairs(chars) do
		known[c.guid] = true
		items[#items + 1] = { id = c.guid, text = escape(c.name or "?"), icon = "person", rgb = classRGB(c.classFile), classFile = c.classFile,
			divider = #items == 1 or nil }
	end
	return items, known[self.char] and self.char or View.ALL, known
end

function View.refresh(f)
	local items, open, known = View:Items()
	if not known[View.char] then View.char = View.ALL end
	f.chars:SetItems(items, View.char)
	if f.pick then f.pick:Follow(f.chars) end
	local kinds = { { id = View.ALL, text = L[View.KIND_LABEL.all] } }
	for _, k in ipairs(D().KINDS) do kinds[#kinds + 1] = { id = k, text = L[View.KIND_LABEL[k]] } end
	f.kinds:SetItems(kinds, View.kind)
	View.Layout(f)
	if ns.Shell then ns.Shell:SectionsChanged("diary") end
	local guid = View.char ~= View.ALL and View.char or nil
	local since = D():Since(guid)
	f.since:SetText(since and L["DIARY_SINCE"]:format(ns.Dates.Day(since)) or L["DIARY_SINCE_NONE"])
	local rows = View:Rows()
	View.rows = rows
	local empty = #rows == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	f.table:SetData(rows, true)
	if empty then
		local filtered = View.search ~= "" or View.kind ~= View.ALL
		f.empty:SetText(L[filtered and "DIARY_NO_MATCH" or "DIARY_EMPTY"])
		f.foot:SetText(L["DIARY_NOTE"])
	else
		f.foot:SetText(L["DIARY_FOOT"]:format(#rows))
	end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("diary", { label = L["VIEW_DIARY"], order = 78.2, dest = "personal", search = true, guildless = true,
		visible = function() return D() ~= nil and D().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			View.refresh(f)
		end,
		sections = function() return View:Items() end, showSection = function(id) return View:SetChar(id) end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.DiaryView = View
	if ns.Bus then
		ns.Bus:On("DIARY_CHANGED", function() View:Changed() end)
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
	end
end
