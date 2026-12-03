-- RaresView: the "Sightings" page of the Community destination (M15.2; SPEC-19 §3.5; ui-style §9.9, §9.11). Lua 5.1.
-- The rare sightings seen and received in the last two hours, kept in memory only: Rare (with the icon of its
-- classification), Zone, Seen, By and State, every column sorting, the newest first. The tooltip of a row names who else
-- saw it. Above the table: the switch "Share and receive rare sightings" and Share my target; while a sighting waits for
-- Share, a line names it with its button. Shown only while this player chose the feature.
--   View.RareText(row), View.ByText(row), View.StateText(row), View.SeenText(row), View.TipLines(row)   plain texts
--   View:Share()              Share my target
--   View:ShareWaiting()       the newest sighting waiting for Share
--   View:Toggle(on)           the player's switch
--   View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.RaresView, ns.modules = View, ns.modules or {}
ns.modules.RaresView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, concat, max = ipairs, tostring, table.concat, math.max

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 44
View.WAIT_HEIGHT = 40       -- the line of a sighting waiting for Share
View.FOOT_HEIGHT = 40
View.AGE_TICK = 30          -- seconds between two redraws of the ages while the page shows
-- the icon of each classification (Material Symbols, already in the atlas)
View.ICONS = { rare = "visibility", rareelite = "crown", worldboss = "skull", elite = "star" }

View.search = ""

local function R() return ns.Rares end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.RareText(row) return escape(row.n) end

function View.ByText(row)
	local name = row.mine and L["RARES_YOU"] or escape(row.by or "?")
	if #(row.also or {}) > 0 then name = ("%s (+%d)"):format(name, #row.also) end
	return name
end

function View.StateText(row) return L[row.s == "dead" and "RARES_DEAD" or "RARES_ALIVE"] end

function View.SeenText(row, t)
	return ns.Provenance.AgeText(max(0, (t or ns.Compat.ServerTime()) - row.at))
end

function View.TipLines(row)
	local out = { View.RareText(row) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(L["RARES_CLASS_" .. row.c:upper()])
	add(escape(row.z))
	add(View.SeenText(row) .. " · " .. View.StateText(row))
	add(L["RARES_SEEN_BY"]:format(row.mine and L["RARES_YOU"] or escape(row.by or "?")))
	if #(row.also or {}) > 0 then
		local names = {}
		for i, n in ipairs(row.also) do names[i] = escape(n) end
		add(L["RARES_ALSO"]:format(concat(names, ", ")))
	end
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

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

local function result(count, why)
	View.status = R().ResultText(count, why)
	View.statusToken = count and "text-2" or "warn"
	View:Redraw()
	if count then return count end
	return nil, why
end

function View:Share() return result(R():ShareTarget()) end

function View:ShareWaiting()
	local waiting = R():PendingList()[1]
	if not waiting then return result(nil, "gone") end
	return result(R():Confirm(waiting.id))
end

function View:Toggle(on)
	self.status = nil
	return ns.Community:SetMe("rares", on)
end

function View:Rows()
	local out = {}
	local needle = self.search ~= "" and Fold(self.search) or nil
	for _, r in ipairs(R() and R():List() or {}) do
		if not needle or Fold(r.n):find(needle, 1, true) or Fold(r.z):find(needle, 1, true) then out[#out + 1] = r end
	end
	return out
end

function View:Open()
	if not (R() and R().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("rares") and true or false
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
		col("rare", "RARES_COL_RARE", { flex = 1, text = View.RareText, value = function(r) return r.n end,
			render = function(cell, r)
				cell:SetText(ns.Assets.SurfaceIconText(View.ICONS[r.c], 14, true) .. " " .. View.RareText(r))
				Theme.Text(cell, "text-1")
			end }),
		col("zone", "RARES_COL_ZONE", { flex = 1, text = function(r) return escape(r.z) end,
			value = function(r) return r.z end, token = function() return "text-2" end }),
		col("seen", "RARES_COL_SEEN", { width = 110, text = View.SeenText, value = function(r) return r.at end,
			token = function() return "text-2" end }),
		col("by", "RARES_COL_BY", { width = 140, text = View.ByText, value = View.ByText,
			render = function(cell, r)
				cell:SetText(View.ByText(r))
				if r.byClass and not r.mine then Widgets.PaintName(cell, r.byClass) else Theme.Text(cell, "text-2") end
			end }),
		col("state", "RARES_COL_STATE", { width = 80, text = View.StateText,
			value = function(r) return r.s == "dead" and 2 or 1 end,
			token = function(r) return r.s == "dead" and "text-3" or "text-1" end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then
			Widgets.Tooltip.Show(self, ns.MemberCard.ClickHint(View.TipLines(self.data), self.data.by), "BOTTOM")
		end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

function View.build(f)
	View.frame = f
	f.switch = Widgets.Switch(f, { onChange = function(on) View:Toggle(on) end })
	f.switch:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
	f.switchLabel = Widgets.Text(f, "Body", "text-1", "LEFT")
	f.switchLabel:SetPoint("LEFT", f.switch, "RIGHT", 12, 0)
	f.switchLabel:SetText(L["RARES_SWITCH"])
	f.share = Widgets.Button(f, { icon = ns.Assets.ActionIcon("RARES_SHARE_TARGET"), text = L["RARES_SHARE_TARGET"], style = "tonal", dense = true,
		onClick = function() View:Share() end })
	f.share:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	f.waitButton = Widgets.Button(f, { icon = ns.Assets.ActionIcon("RARES_SHARE"), text = L["RARES_SHARE"], style = "tonal", dense = true,
		onClick = function() View:ShareWaiting() end })
	f.waitButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -View.TOOLBAR_HEIGHT)
	f.wait = Widgets.Text(f, "Body", "text-1", "LEFT")
	f.wait:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -View.TOOLBAR_HEIGHT - 8)
	f.wait:SetPoint("RIGHT", f.waitButton, "LEFT", -12, 0)
	f.wait:SetWordWrap(false)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "community.rares", sort = { id = "seen", desc = true }, rowSetup = setupRow,
		member = function(r) return r.by end })
	f.note = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 4)
	f.note:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.note:SetWordWrap(true)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("eye"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - View.WAIT_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
end

function View.refresh(f)
	local list = View:Rows()
	View.rows = list
	f.switch:SetOn(ns.Community.Me("rares"), true)
	local waiting = R():PendingList()[1]
	View.waiting = waiting
	f.wait:SetShown(waiting ~= nil)
	f.waitButton:SetShown(waiting ~= nil)
	if waiting then f.wait:SetText(L["RARES_NOTICE_ASK"]:format(escape(waiting.n), escape(waiting.z))) end
	local top = View.TOOLBAR_HEIGHT + (waiting and View.WAIT_HEIGHT or 0)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "RARES_NO_MATCH" or "RARES_EMPTY"]) end
	f.table:SetData(list, true)
	say(f.note, View.status or L["RARES_NOTE"], View.status and View.statusToken or "text-3")
	View.drawn = (View.drawn or 0) + 1
end

-- The ages move on while the page shows.
local function tick(on)
	if on and not View.ticker then
		View.ticker = ns.Compat.NewTicker(View.AGE_TICK, function() View:Changed() end)
	elseif not on and View.ticker then
		View.ticker:Cancel()
		View.ticker = nil
	end
end

if ns.Shell then
	ns.Shell:RegisterView("rares", { label = L["VIEW_RARES"], order = 62, dest = "community", search = true,
		visible = function() return R() ~= nil and R().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() tick(true) View:Redraw() end)
			f:SetScript("OnHide", function() tick(false) View.status = nil end)
			tick(true)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.RaresView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("RARE_SEEN", changed)
		ns.Bus:On("COMMUNITY_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.status = "", nil
			changed()
		end)
	end
end
