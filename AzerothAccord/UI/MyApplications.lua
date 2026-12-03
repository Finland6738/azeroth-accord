-- MyApplicationsView: the page *My applications* of the guild-less home (M22.2; SPEC-25 §9.1, §15.8; SPEC-10 Q154,
-- Q229, Q233; owner's decisions 5, 7 and 8 of docs/roadmap/M22-guild-applications.md). Lua 5.1.
-- One row per application of this account (Data/Applications.lua, ApplyModel.Rows): the guild, the character that
-- applied, the day it was sent, the status (an icon and the word, never the colour alone) and what comes next with that
-- guild (when it expires and the days left, with a warning in the last week, #507; the day a new application opens, or never again). A blocked player reads only *Not accepted*
-- (Q229). *Withdraw* on an open application asks first, saying a new application to that guild waits a week.
-- *Send again* (review M-12, #454) on a "sent" application, when a member of that guild was reached in this session:
-- the same application goes again through that member, at once (Applications:SendAgain); not a new one, same expiry.
-- An answer the player has not seen yet (APPLICATION_NOTICE) puts a badge on the page and on the Guilds destination; the
-- row says *New*; opening the page marks them seen.
--   View:Rows(), View:AskWithdraw(id), View:ConfirmWithdraw() -> record | false, View:SendAgain(id) -> record | false,
--   View:Visible()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.MyApplicationsView, ns.modules = View, ns.modules or {}
ns.modules.MyApplicationsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs = ipairs

View.ROW_HEIGHT = 40
View.COL_WITHDRAW = 128
View.COL_RESEND = 128
View.DIALOG = "AzerothAccordWithdrawDialog"

local function M() return ns.ApplyModel end
local function Ap() return ns.Applications end

function View.Visible()
	return M() ~= nil and M().Enabled() and ns.Shell ~= nil and ns.Shell.Guildless()
end

function View:Rows() return M().Rows() end

-- Marks every notice seen (the page is on screen).
function View:MarkSeen()
	local A = Ap()
	if not A then return end
	for _, rec in ipairs(A:Unseen()) do A:MarkSeen(rec.id) end
end

---------------------------------------------------------------------------------------------------------------------
-- Withdraw (with its confirmation)
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local d = Widgets.Dialog(UIParent, View.DIALOG, { width = 440, height = 220 })
	d:SetTitle(L["APP_WITHDRAW_TITLE"])
	d.body = Widgets.Text(d.card, "Body", "text-2", "LEFT")
	d.body:SetWordWrap(true)
	d.body:SetPoint("TOPLEFT", d.card, "TOPLEFT", 24, -64)
	d.body:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -24, -64)
	d.cancel = Widgets.Button(d.card, { text = L["APP_CANCEL"], style = "text", dense = true,
		onClick = function() View.pending = nil d:Close() end })
	d.ok = Widgets.Button(d.card, { text = L["APP_WITHDRAW"], icon = ns.Assets.ActionIcon("APP_WITHDRAW"), style = "filled",
		dense = true, onClick = function() View:ConfirmWithdraw() end })
	d:SetActions({ d.cancel, d.ok })
	return d
end

-- The first step: the confirmation, with the day a new application to that guild opens.
function View:AskWithdraw(id)
	local rec = Ap() and Ap():Get(id)
	if not rec then return false, "unknown" end
	self.pending = id
	local text = M().WithdrawText(rec)
	self.confirmText = text
	if CreateFrame and UIParent then
		self.dialog = self.dialog or buildDialog()
		self.dialog.body:SetText(text)
		self.dialog:Open()
	end
	return true, text
end

-- *Send again through this member*: the member of the row (ApplyModel.Rows), at once (nothing to confirm: nothing is lost).
function View:SendAgain(id)
	local row
	for _, r in ipairs(self:Rows()) do if r.id == id then row = r end end
	local rec, why = Ap():SendAgain(id, row and row.resendVia or nil)
	if not rec and ns.addon then ns.addon:Print(M().ErrorText(why)) end
	self:Redraw()
	return rec, why
end

function View:ConfirmWithdraw()
	local id = self.pending
	self.pending = nil
	if self.dialog then self.dialog:Close() end
	if not id then return false, "none" end
	local rec, why = Ap():Withdraw(id)
	self:Redraw()
	return rec, why
end

---------------------------------------------------------------------------------------------------------------------
-- The table
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, key and L[key] or ""
		return opts
	end
	return {
		col("guild", "APP_COL_GUILD", { flex = 1.2, text = function(r) return r.guild end,
			render = function(cell, r)
				local t = r.guild or ""
				if r.unseen then t = t .. "  ·  " .. L["APP_NEW"] end
				cell:SetText(t)
				Theme.Text(cell, r.unseen and "accent-text" or "text-1")
			end }),
		col("who", "APP_COL_CHAR", { flex = 0.9, text = function(r) return r.who end, token = function() return "text-2" end }),
		col("sent", "APP_COL_SENT", { width = 100, mono = true, text = function(r) return r.sentText end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
		col("status", "APP_COL_STATUS", { width = 230, text = function(r) return r.status end,
			value = function(r) return r.rank end, token = function(r) return r.token end,
			render = function(cell, r)
				local red, green, blue = Theme.Color(r.token)
				cell:SetText(ns.Assets.IconText(r.icon, 14, true, red, green, blue) .. " " .. (r.status or ""))
				Theme.Text(cell, r.token)
			end }),
		col("detail", "APP_COL_NEXT", { flex = 1.4, text = function(r) return r.detail end,
			token = function(r) return r.soon and "warn" or "text-2" end,
			render = function(cell, r)
				local token = r.soon and "warn" or "text-2"
				local text = r.detail or ""
				if r.soon then
					local red, green, blue = Theme.Color(token)
					text = ns.Assets.IconText("warning", 14, true, red, green, blue) .. " " .. text
				end
				cell:SetText(text)
				Theme.Text(cell, token)
			end }),
		col("withdraw", nil, { width = View.COL_WITHDRAW + View.COL_RESEND, sortable = false, text = function() return "" end }),
	}
end

local function rowSetup(row)
	row.withdraw = Widgets.Button(row, { text = L["APP_WITHDRAW"], icon = ns.Assets.ActionIcon("APP_WITHDRAW"), style = "text",
		height = Widgets.HEIGHT.small, onClick = function() if row.data then View:AskWithdraw(row.data.id) end end })
	Widgets.Tooltip.Attach(row.withdraw, function() return { L["APP_WITHDRAW"], L["APP_WITHDRAW_TIP"] } end, "LEFT")
	row.resend = Widgets.Button(row, { text = L["APP_SEND_AGAIN"], icon = ns.Assets.ActionIcon("APP_SEND_AGAIN"),
		style = "text", height = Widgets.HEIGHT.small, onClick = function() if row.data then View:SendAgain(row.data.id) end end })
	Widgets.Tooltip.Attach(row.resend, function() return { L["APP_SEND_AGAIN"], M().ResendTip(row.data) } end, "LEFT")
	Widgets.Tooltip.Attach(row, function(r)
		local d = r.data
		if not d then return nil end
		local lines = { d.guild, { text = d.status, token = d.token } }
		if d.detail ~= "" then lines[#lines + 1] = { text = d.detail, token = "text-2" } end
		if d.warning then lines[#lines + 1] = { text = d.warning, token = "warn" } end
		if d.message then lines[#lines + 1] = { text = d.message, token = "text-3" } end
		return lines
	end, "LEFT")
end

local function rowUpdate(t, row, data)
	local pos = t.pos
	local last = pos and pos[#pos]
	row.withdraw:ClearAllPoints()
	row.withdraw:SetPoint("RIGHT", row, "LEFT", last and (last.x + last.w - 4) or 0, 0)
	row.withdraw:SetShown(data.canWithdraw == true)
	row.resend:ClearAllPoints()
	row.resend:SetPoint("RIGHT", row.withdraw, "LEFT", -4, 0)
	row.resend:SetShown(data.canResend == true)
end

function View:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	local rows = self:Rows()
	self.rows = rows
	local open = 0
	for _, r in ipairs(rows) do if r.open then open = open + 1 end end
	Widgets.Say(f.count, #rows > 0 and L["APP_LIST_COUNT"]:format(open, Ap().OPEN_MAX) or "", "text-3")
	f.table:SetData(rows, true)
	self:MarkSeen()
end

function View.build(f)
	View.frame = f
	f.once = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.once:SetWordWrap(true)
	f.once:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -4)
	f.once:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.once:SetText(L["APP_ONCE"])
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.count:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -44)
	f.count:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 8, maxPool = 30,
		memory = "guilds.applications", sort = { id = "sent", desc = true }, emptyIcon = "assignment",
		emptyText = L["APP_LIST_EMPTY"],
		rowSetup = rowSetup,
		rowUpdate = function(row, data) rowUpdate(f.table, row, data) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -66)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f:SetScript("OnShow", function() View:Redraw() end)
	f:SetScript("OnSizeChanged", function() View:Redraw() end)
end

if ns.Shell then
	ns.Shell:RegisterView("applications", { label = L["VIEW_APPLICATIONS"], order = 72, dest = "guilds", guildless = true,
		visible = View.Visible,
		badge = function() return M() and M().Unseen() or 0 end,
		build = function(f)
			View.build(f)
			View:Redraw()
		end })
end

if ns.addon then
	ns.addon.MyApplicationsView = View
	if ns.Bus then
		ns.Bus:On("APPLICATION_CHANGED", function()
			View:Redraw()
			if ns.Shell and ns.Shell.UpdateBadges then ns.Shell:UpdateBadges() end
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.pending = nil
			if View.dialog then View.dialog:Close() end
		end)
	end
end
