-- CollectionsView: "Collections", a page of the Personal destination (issue #526, review I-31; SPEC-23 §2.13;
-- SPEC-10 Q356-Q360; ui-style §9.9, §9.11). Lua 5.1.
-- Three chips (Mounts, Pets, Toys) with their counts, one line under them (312 of 480 mounts collected), a table of what the
-- account has collected of the chosen kind (the game's own icon and the name, sorted by name; the search of the bar filters
-- it), and a foot that says when it was read and by which character. Read-only: no row has a button. A kind the client cannot
-- read and that was never read says so instead of an empty table. The page is not in the menu when the client has none of
-- the three journals and nothing was ever read (Collections.Available). The shell puts the card around the page.
-- Everything here stays on this computer (SPEC-23 PER-01); the demo shows invented entries (PER-08).
--   View.NameText(row), .SummaryText(entry), .FootText(entry, summary), .ChipText(summary)
--   View:SetKind(id), :SetSearch(text), :Rows(), :Open(kind)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.CollectionsView, ns.modules = View, ns.modules or {}
ns.modules.CollectionsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring = type, ipairs, tostring

View.ROW_HEIGHT = 32
View.BAR_HEIGHT = 40
View.SUMMARY_HEIGHT = 24
View.FOOT_HEIGHT = 24
View.ICON = "diamond"   -- collecting (docs/specs/ui-icons.md); the chips carry words only
View.KIND_LABEL = { mounts = "COLL_KIND_MOUNTS", pets = "COLL_KIND_PETS", toys = "COLL_KIND_TOYS" }
View.NONE_TEXT = { mounts = "COLL_NONE_MOUNTS", pets = "COLL_NONE_PETS", toys = "COLL_NONE_TOYS" }
View.SUMMARY = { mounts = { "COLL_SUM_MOUNTS", "COLL_SUM_MOUNTS_OF" }, pets = { "COLL_SUM_PETS" },
	toys = { "COLL_SUM_TOYS", "COLL_SUM_TOYS_OF" } }

View.kind = "mounts"
View.search = ""

local function C() return ns.Collections end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.NameText(row)
	local name = row.name and escape(row.name) or L["COLL_UNNAMED"]:format(row.id or 0)
	if row.icon then return ("|T%s:16:16:0:0|t %s"):format(tostring(row.icon), name) end
	return name
end

function View.ChipText(s) return L["COLL_CHIP"]:format(L[View.KIND_LABEL[s.kind]], s.collected or 0) end

-- "312 of 480 mounts collected", or without the total where the game gives none (pets).
function View.SummaryText(s)
	local keys = View.SUMMARY[s.kind]
	if s.total and keys[2] then return L[keys[2]]:format(s.collected, math.max(s.total, s.collected)) end
	return L[keys[1]]:format(s.collected)
end

-- When it was read and by whom; for the toys also the filter of the toy box (Q358).
function View.FootText(s, by)
	local text
	if not s.at then
		text = L["COLL_NEVER"]
	else
		local age = ns.Provenance.AgeText(math.max(0, now() - s.at))
		text = by and L["COLL_FOOT_BY"]:format(age, escape(by)) or L["COLL_FOOT"]:format(age)
	end
	if s.kind == "toys" and s.filtered then text = text .. "  ·  " .. L["COLL_FILTER"] end
	return text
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

function View:SetKind(id)
	self.kind = View.KIND_LABEL[id] and id or "mounts"
	self:Redraw()
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

function View:Rows()
	if not (C() and C().Enabled()) then return {} end
	return C():Rows(self.kind, self.search)
end

-- Opens the page, on one kind when given.
function View:Open(kind)
	if not (C() and C().Available() and ns.Shell) then return false end
	if kind and View.KIND_LABEL[kind] then self.kind = kind end
	local shown = ns.Shell:OpenView("collections") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	return { { id = "name", title = L["COLL_COL_NAME"], flex = 1, text = View.NameText,
		value = function(r) return (r.name or ""):lower() end, token = function() return "text-1" end } }
end

function View.build(f)
	View.frame = f
	f.kinds = Widgets.ChipRow(f, function(id) View:SetKind(id) end)
	f.kinds:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.kinds:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.summary = Widgets.Text(f, "Body", "text-2", "LEFT")
	f.summary:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -View.BAR_HEIGHT - 4)
	f.summary:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.summary:SetWordWrap(false)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.collections", sort = { id = "name" } })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.BAR_HEIGHT - View.SUMMARY_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.foot = Widgets.Text(f, "Body", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 4)
	f.foot:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.foot:SetWordWrap(false)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords(View.ICON))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.BAR_HEIGHT - View.SUMMARY_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", f, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", f, "RIGHT", -24, 0)
end

function View.refresh(f)
	local sums = C():Summary()
	local current
	local chips = {}
	for _, s in ipairs(sums) do
		chips[#chips + 1] = { id = s.kind, text = View.ChipText(s) }
		if s.kind == View.kind then current = s end
	end
	f.kinds:SetItems(chips, View.kind)
	current = current or sums[1]
	local rows = View:Rows()
	local empty = #rows == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	f.table:SetData(rows, true)
	if current.saved then
		f.summary:SetText(View.SummaryText(current))
	else
		f.summary:SetText("")
	end
	if empty then
		local text
		if not current.saved and not current.readable then
			text = L[View.NONE_TEXT[current.kind]]
		elseif View.search ~= "" and current.collected > 0 then
			text = L["COLL_NO_MATCH"]
		else
			text = L["COLL_EMPTY"]
		end
		f.empty:SetText(text)
	end
	f.foot:SetText(View.FootText(current, C():By()))
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("collections", { label = L["VIEW_COLLECTIONS"], order = 78.6, dest = "personal", search = true,
		guildless = true,
		visible = function() return C() ~= nil and C().Available() end,
		build = function(f)
			View.build(f)
			if C() then C():Refresh() end   -- the first opening: the frame is made while it is shown, so OnShow does not run
			f:SetScript("OnShow", function()
				if C() then C():Refresh() end
				View:Redraw()
			end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.CollectionsView = View
	if ns.Bus then
		ns.Bus:On("COLLECTIONS_CHANGED", function()
			-- the page enters the menu (or leaves it) when a journal first answers
			local on = C() ~= nil and C().Available() or false
			if on ~= View.listed then
				View.listed = on
				if ns.Shell and ns.Shell.Refresh then ns.Shell:Refresh() end
			end
			View:Changed()
		end)
	end
end
