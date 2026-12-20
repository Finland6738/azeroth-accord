-- TimersView: "Timers", the third page of the Personal destination (M19.4; SPEC-23 §2.4; ui-style §9.9, §9.11). Lua 5.1.
-- Above the table the time to the daily and to the weekly reset; then one row per profession cooldown, saved instance
-- and mail about to go of every character of this WoW account: Character (in its class colour), Kind, What, Ends (the
-- time left, "Ready" for a cooldown that ended), Detail (the bosses killed of a lockout, the items of the mail). Every
-- column sorts; the search box filters by character and by what. The tooltip of a lockout lists its bosses, killed or
-- not; every tooltip gives the age of the read. Everything here stays on this computer (SPEC-23 PER-01).
--   View.KindText(row), .WhatText, .EndsText(row, t), .DetailText, .ResetsText(daily, weekly), .LeftText(seconds)
--   View.TipLines(row, t), View:SetSearch(text), :Rows(), :Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.TimersView, ns.modules = View, ns.modules or {}
ns.modules.TimersView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, floor, max, lower = type, ipairs, tostring, math.floor, math.max, string.lower

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 40
View.TICK = 30             -- seconds: the times left move on while the page shows
View.SOON = 2 * 86400      -- mail with less than this left has the warning colour
View.KIND_ORDER = { cooldown = 1, lockout = 2, mail = 3 }

View.search = ""

local function T() return ns.Timers end
local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end
local function age(at, t) return ns.Provenance.AgeText(max(0, (t or now()) - at)) end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- "3 d 4 h", "5 h 20 min", "12 min": the time left, rounded up to the minute.
function View.LeftText(seconds)
	local m = floor((max(0, seconds or 0) + 59) / 60)
	if m >= 1440 then return L["TMR_DAYS"]:format(floor(m / 1440), floor((m % 1440) / 60)) end
	if m >= 60 then return L["TMR_HOURS"]:format(floor(m / 60), m % 60) end
	return L["TMR_MINUTES"]:format(m)
end

function View.ResetsText(daily, weekly)
	local out = {}
	out[#out + 1] = L["TMR_RESET_DAILY"]:format(daily and View.LeftText(daily) or L["TMR_UNKNOWN"])
	out[#out + 1] = L["TMR_RESET_WEEKLY"]:format(weekly and View.LeftText(weekly) or L["TMR_UNKNOWN"])
	return table.concat(out, " · ")
end

function View.CharText(row)
	local name = escape(row.char or "?")
	if row.isSelf then name = name .. " " .. L["MYCH_YOU"] end
	return name
end

local KIND = { cooldown = "TMR_KIND_COOLDOWN", lockout = "TMR_KIND_LOCKOUT", mail = "TMR_KIND_MAIL" }
function View.KindText(row) return L[KIND[row.kind] or "TMR_KIND_COOLDOWN"] end

function View.WhatText(row)
	if row.kind == "mail" then return L["TMR_MAIL_WHAT"] end
	local name = escape(row.name or "?")
	if row.kind == "lockout" and row.detail then name = name .. " (" .. escape(row.detail) .. ")" end
	return name
end

function View.EndsText(row, t)
	t = t or now()
	if row.kind == "cooldown" and row.ends <= t then return L["TMR_READY"] end
	return View.LeftText(row.ends - t)
end

local function money(copper) return ns.BankView and ns.BankView.MoneyText(copper) or tostring(copper) end

function View.DetailText(row)
	if row.kind == "lockout" then
		local text = (row.killed and row.total) and L["TMR_BOSSES"]:format(row.killed, row.total) or ""
		if row.extended then text = (text ~= "" and text .. " " or "") .. L["TMR_EXTENDED"] end
		return text
	end
	if row.kind == "mail" then
		local parts = {}
		if (row.count or 0) > 0 or not row.money then parts[1] = L["TMR_MAIL_ITEMS"]:format(row.count or 0) end
		if row.money then parts[#parts + 1] = money(row.money) end
		return table.concat(parts, " · ")
	end
	return ""
end

local function endsToken(row, t)
	t = t or now()
	if row.kind == "cooldown" then return row.ends <= t and "ok" or "text-2" end
	if row.kind == "mail" and row.ends - t < View.SOON then return "warn" end
	return "text-2"
end

function View.TipLines(row, t)
	t = t or now()
	local out = { View.WhatText(row) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(View.CharText(row))
	if row.kind == "lockout" then
		add(L["TMR_TIP_RESET"]:format(View.LeftText(row.ends - t)))
		for _, b in ipairs(row.bosses or {}) do
			add(L[b.killed and "TMR_TIP_KILLED" or "TMR_TIP_ALIVE"]:format(escape(b.name or "?")), b.killed and "text-3" or "text-1")
		end
	elseif row.kind == "mail" then
		local left = View.LeftText(row.ends - t)
		if (row.count or 0) > 0 or not row.money then add(L["TMR_TIP_MAIL"]:format(row.count or 0, left), "warn") end
		if row.money then add(L["TMR_TIP_MAIL_MONEY"]:format(money(row.money), left), "warn") end
	elseif row.ends <= t then
		add(L["TMR_TIP_READY"], "ok")
	else
		add(L["TMR_TIP_ENDS"]:format(View.LeftText(row.ends - t)))
	end
	if type(row.at) == "number" then
		add(L["TMR_TIP_READ"]:format(age(row.at, t)), "text-3")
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

local function matches(row, needle)
	if needle == "" then return true end
	for _, s in ipairs({ row.char, row.name, row.detail }) do
		if type(s) == "string" and Fold(s):find(needle, 1, true) then return true end
	end
	return false
end

function View:Rows()
	local all = T() and T():Rows() or {}
	local needle, out = Fold(self.search or ""), {}
	for _, r in ipairs(all) do
		if matches(r, needle) then out[#out + 1] = r end
	end
	return out
end

function View:Open()
	if not (T() and T().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("timers") and true or false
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
		col("char", "TMR_COL_CHAR", { flex = 1.1, text = View.CharText, value = function(r) return r.char end,
			render = function(cell, r)
				cell:SetText(View.CharText(r))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("kind", "TMR_COL_KIND", { width = 96, text = View.KindText,
			value = function(r) return View.KIND_ORDER[r.kind] end, token = function() return "text-2" end }),
		col("what", "TMR_COL_WHAT", { flex = 1.5, text = View.WhatText, value = function(r) return r.name or "" end,
			token = function() return "text-1" end }),
		col("ends", "TMR_COL_ENDS", { width = 104, align = "RIGHT", mono = true, text = function(r) return View.EndsText(r) end,
			value = function(r) return r.ends end, token = function(r) return endsToken(r) end }),
		col("detail", "TMR_COL_DETAIL", { flex = 0.9, text = View.DetailText,
			value = function(r) return r.killed or r.count or 0 end, token = function() return "text-2" end }),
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
	f.resets = Widgets.Text(f, "title-medium", "text-1", "LEFT")
	f.resets:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -12)
	f.resets:SetWordWrap(false)
	-- the crafter's choice (#522): the cooldowns go to the guild only when this is on; only with a guild
	f.shareSwitch = Widgets.Switch(f, { on = false, onChange = function(on) if ns.CooldownShare then ns.CooldownShare:SetOn(on) end end })
	f.shareSwitch:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -8)
	f.shareText = Widgets.Text(f, "Small", "text-2", "RIGHT")
	f.shareText:SetPoint("RIGHT", f.shareSwitch, "LEFT", -8, 0)
	f.shareText:SetWordWrap(false)
	f.resets:SetPoint("RIGHT", f.shareText, "LEFT", -12, 0)
	Widgets.Tooltip.Attach(f.shareSwitch, function() return { L["TMR_SHARE"], L["TMR_SHARE_TIP"], { text = L["TMR_SHARE_TIP2"], token = "text-3" } } end, "BOTTOM")
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.timers", sort = { id = "ends" }, rowSetup = setupRow })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("schedule"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", f, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", f, "RIGHT", -24, 0)
end

function View.refresh(f)
	local list = View:Rows()
	View.rows = list
	local daily, weekly = T().Resets()
	say(f.resets, View.ResetsText(daily, weekly), "text-1")
	local C = ns.CooldownShare
	local guild = C ~= nil and C.Enabled() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
	f.shareSwitch:SetShown(guild)
	f.shareText:SetShown(guild)
	if guild then
		f.shareText:SetText(L["TMR_SHARE"])
		f.shareSwitch:SetOn(C.On(), true)
	end
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "TMR_NO_MATCH" or "TMR_EMPTY"]) end
	f.table:SetData(list, true)
	View.drawn = (View.drawn or 0) + 1
end

local function tick(on)
	if on and not View.ticker then
		View.ticker = ns.Compat.NewTicker(View.TICK, function() View:Changed() end)
	elseif not on and View.ticker then
		View.ticker:Cancel()
		View.ticker = nil
	end
end

if ns.Shell then
	ns.Shell:RegisterView("timers", { label = L["VIEW_TMR"], order = 77, dest = "personal", search = true, guildless = true,
		visible = function() return T() ~= nil and T().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() tick(true) View:Redraw() end)
			f:SetScript("OnHide", function() tick(false) end)
			tick(true)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.TimersView = View
	if ns.Bus then
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
		ns.Bus:On("INVENTORY_CHANGED", function() View:Changed() end)
		ns.Bus:On("COOLDOWN_SHARE_CHANGED", function() View:Changed() end)   -- #522
		ns.Bus:On("GUILD_CHANGED", function() View:Changed() end)
	end
end
