-- MotdView: the "MOTD history" page of the Home destination (M14.3; SPEC-18 §4.6; ui-style §9.11). Lua 5.1.
-- A table of the guild messages, newest first; every column sorts (ui-style §9.9). The tooltip of a row has the whole
-- message, who recorded it (never "who wrote it": the game does not say), whether this computer saw it too and the
-- entries that make the row. Officers select a row and press Hide entry (the second click, Confirm, writes it) or Show
-- again. A line under the table says since when the history goes. No filled button: the page only reads.
-- Only with the switch "bulletin".
--   View.DateText(row), View.StatusText(row), View.TipLines(row)      plain texts
--   View:Select(id), View:Press(id)    Hide entry: first click "armed", second true, or false and a reason; Show again
--   View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.MotdView, ns.modules = View, ns.modules or {}
ns.modules.MotdView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, max, date = ipairs, tostring, math.max, date
local concat = table.concat

View.ROW_HEIGHT = 32
View.FOOT_HEIGHT = 40        -- since when, and the officers' button
View.NOTE_HEIGHT = 20        -- the line about who wrote a message
View.REFRESH_DELAY = 0.4

View.search = ""
View.selected = nil          -- the id of the selected row
View.armed = nil             -- the id whose Hide entry was clicked once

local function M() return ns.MotdHistory end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local function stamp(t) return ns.Dates.Time(t) end
local function dayText(t) return ns.Dates.Day(t) end

-- "2026-11-12 21:04", or "between 2026-11-10 and 2026-11-12" when the change was found later.
function View.DateText(row)
	if not row.after then return stamp(row.at) end
	local from, to = dayText(row.after), dayText(row.at)
	if from == to then return L["MOTD_ON_DAY"]:format(to) end
	return L["MOTD_BETWEEN"]:format(from, to)
end

function View.MessageText(row)
	if row.text == "" then return L["MOTD_CLEARED"] end
	return escape(row.text)
end

function View.StatusText(row)
	if row.hidden then return L["MOTD_HIDDEN"] end
	if row.current then return L["MOTD_CURRENT"] end
	return ""
end

local function statusToken(row)
	if row.current then return "accent-text" end
	return "text-3"
end

function View.TipLines(row)
	local out = { View.DateText(row) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(View.MessageText(row), "text-1")
	for _, r in ipairs(row.recorders) do
		add(L["MOTD_RECORDED"]:format(escape(r.name), stamp(r.at)))
	end
	if row.after then add(L["MOTD_FOUND_LATER"]:format(stamp(row.after)), "text-3") end
	if row.here then add(L["MOTD_SEEN_HERE"], "text-3") end
	if row.hidden then add(L["MOTD_HIDDEN_NOTE"], "warn") end
	local zone = ns.Dates.RealmTip(row.at)
	if zone then add(zone, "text-3") end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

-- The data changed: one redraw after the burst, only while the page is visible.
function View:Changed()
	if self.timer or not (self.frame and self.frame:IsVisible()) then return end
	self.timer = true
	local scheduled = ns.Compat.After(View.REFRESH_DELAY, function()
		View.timer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.timer = nil self:Redraw() end
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.armed, self.error = id, nil, nil end
	self:Redraw()
end

local function find(id)
	for _, row in ipairs(View.rows or {}) do
		if row.id == id then return row end
	end
	return nil
end

-- Hide entry: the first click asks (the button says Confirm), the second one writes it. A hidden row is shown again at
-- once.
function View:Press(id)
	self:Select(id)
	local row = find(id)
	if not row then return false, "missing" end
	local ok, why
	if row.hidden then
		ok, why = M():Restore(row.ids)
	else
		if self.armed ~= id then
			self.armed, self.error = id, nil
			self:Redraw()
			return "armed"
		end
		ok, why = M():Hide(row.ids)
	end
	self.armed = nil
	self.error = not ok and L["MOTD_ERR"] or nil
	self:Redraw()
	if not ok then return false, why end
	return true
end

function View:Open()
	if not (M() and M().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("motd") and true or false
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
		col("date", "MOTD_COL_DATE", { tip = ns.Dates.ColumnTip(), width = 220, text = View.DateText, value = function(r) return r.at end,
			token = function(r) return r.hidden and "text-3" or "text-2" end }),
		col("message", "MOTD_COL_MESSAGE", { flex = 1, text = View.MessageText, value = function(r) return r.text end,
			token = function(r) return (r.hidden or r.text == "") and "text-3" or "text-1" end }),
		col("status", "MOTD_COL_STATUS", { width = 90, text = View.StatusText, token = statusToken,
			value = function(r) return r.current and 1 or r.hidden and 3 or 2 end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

function View.build(f)
	View.frame = f
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 12, maxPool = 40, memory = "home.motd",
		sort = { id = "date", desc = true }, rowSetup = setupRow,
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end })
	f.since = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.since:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, View.NOTE_HEIGHT + 2)
	f.note = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 4)
	f.note:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.note:SetWordWrap(false)
	f.hide = Widgets.Button(f, { text = L["MOTD_HIDE"], style = "tonal", dense = true, onClick = function()
		if View.selected then View:Press(View.selected) end
	end })
	f.hide:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.NOTE_HEIGHT + 4)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("history"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -64)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
end

function View.refresh(f)
	local list = M():List({ search = View.search })
	View.rows = list
	local selected = find(View.selected)
	if not selected then View.selected, View.armed = nil, nil end
	local isOfficer = officer()
	local foot = View.NOTE_HEIGHT + View.FOOT_HEIGHT
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, foot)
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "MOTD_NO_MATCH" or "MOTD_EMPTY"]) end
	f.table:SetData(list, true)
	f.hide:SetShown(isOfficer and selected ~= nil)
	if selected then
		f.hide:SetLabel(L[selected.hidden and "MOTD_SHOW_AGAIN" or View.armed == selected.id and "MOTD_CONFIRM" or "MOTD_HIDE"])
	end
	local since = M():Since()
	if View.error then
		say(f.since, View.error, "err")
	elseif selected and View.armed == selected.id then
		say(f.since, L["MOTD_ASK_HIDE"], "warn")
	else
		say(f.since, since and L["MOTD_SINCE"]:format(dayText(since)) or "")
	end
	say(f.note, L["MOTD_NOTE"])
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("motd", { label = L["VIEW_MOTD"], order = 7, dest = "home", search = true,
		visible = function() return M() ~= nil and M().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function()
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
				View:Redraw()
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
				View.armed, View.error = nil, nil
			end)
			if ns.Roster then f.watching = true ns.Roster:Watch() end
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.MotdView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("MOTD_HISTORY_CHANGED", changed)
		ns.Bus:On("MOTD_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.selected, View.armed, View.error = "", nil, nil, nil
			changed()
		end)
	end
end
