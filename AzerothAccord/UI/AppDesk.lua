-- AppDeskView: the page "Applications" of the Officers destination (M22.3; SPEC-25 §15.9; ADR 0038, ADR 0023; SPEC-10
-- Q234-Q236; owner's decisions 3, 4, 6, 9 and 10 of docs/roadmap/M22-guild-applications.md). Lua 5.1.
-- One row per application: who, class, level, roles, the message, the date and the status (an icon and the word, never the
-- colour alone). The columns sort; the chips filter by status and the last one lists the blocked players. Each row has six
-- icon buttons, each with a tooltip that says its word: Whisper player, Invite to guild, Reply, Decline, Archive (or
-- Unarchive), Block. Every button acts on the officer's click only (Data of the model: `click`). Block and Decline ask first;
-- Reply opens a dialog whose text the officer edits and saves.
-- Only with the switch `applications` and only for the GM and the officers (AppDesk.CanSee).
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.AppDeskView, ns.modules = View, ns.modules or {}
ns.modules.AppDeskView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs = ipairs

View.ROW_HEIGHT = 40
View.BUTTON = 30
View.BUTTONS = { "whisper", "invite", "reply", "decline", "archive", "block" }
View.COL_ACTIONS = 6 * View.BUTTON + 8
View.PAGE = "applications"
View.filter = "open"
View.BLOCK_DIALOG = "AzerothAccordBlockDialog"
View.REPLY_DIALOG = "AzerothAccordReplyDialog"
View.DECLINE_DIALOG = "AzerothAccordDeclineDialog"

local function D() return ns.AppDesk end

-- The icon of a button: from the action table (docs/specs/ui-icons.md), by the label's key.
local function icon(key) return ns.Assets.ActionIcon(key) end

-- The tooltip of a row's button: the word, what it does, and why it is off.
local function tip(key, tipKey, why)
	local lines = { L[key], { text = L[tipKey], token = "text-2" } }
	if why then lines[#lines + 1] = { text = why, token = "warn" } end
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- The answer of a button that was refused, in words
---------------------------------------------------------------------------------------------------------------------
function View.WhyText(why)
	if why == "blocked" then return L["REACH_BLOCKED_GUILD"] end   -- Reach.GuildInvite (issue #455)
	local text = L["APPDESK_WHY_" .. tostring(why):upper()]
	return text or L["APPDESK_WHY_OTHER"]:format(tostring(why))
end

local function result(ok, why)
	if not ok and why then ns.addon:Print(View.WhyText(why)) end
	return ok, why
end

---------------------------------------------------------------------------------------------------------------------
-- The dialogs: Block, Decline (a confirmation each) and Reply (the text, editable)
---------------------------------------------------------------------------------------------------------------------
local function confirmDialog(name, title, okKey, okIcon, onOk, onCancel)
	local d = Widgets.Dialog(UIParent, name, { width = 460, height = 230 })
	d:SetTitle(title)
	d.body = Widgets.Text(d.card, "Body", "text-2", "LEFT")
	d.body:SetWordWrap(true)
	d.body:SetPoint("TOPLEFT", d.card, "TOPLEFT", 24, -64)
	d.body:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -24, -64)
	d.cancel = Widgets.Button(d.card, { text = L["APP_CANCEL"], style = "text", dense = true,
		onClick = function() if onCancel then onCancel() end d:Close() end })
	d.ok = Widgets.Button(d.card, { text = L[okKey], icon = okIcon, style = "filled", dense = true, onClick = onOk })
	d:SetActions({ d.cancel, d.ok })
	return d
end

-- Block: the first step names what happens; Block blocks, on the click.
function View:AskBlock(id)
	local text, why = D():AskBlock(id)
	if not text then return false, why end
	if CreateFrame and UIParent then
		self.blockDialog = self.blockDialog or confirmDialog(View.BLOCK_DIALOG, L["APPDESK_BLOCK_TITLE"], "APPDESK_BLOCK",
			icon("APPDESK_BLOCK"), function() View:ConfirmBlock() end, function() D():CancelBlock() end)
		self.blockDialog.body:SetText(text)
		self.blockDialog:Open()
	end
	return true, text
end

function View:ConfirmBlock()
	if self.blockDialog then self.blockDialog:Close() end
	local ok, why = D():ConfirmBlock(true)
	self:Redraw()
	return result(ok, why)
end

-- Decline: the player can never apply to this guild again (APP-04), so it asks.
function View:AskDecline(id)
	local rec = ns.AppInbox:Get(id)
	if not rec then return false, "unknown" end
	self.pendingDecline = id
	local text = L["APPDESK_DECLINE_TEXT"]:format(ns.Compat.ShownName(rec.who))
	self.declineText = text
	if CreateFrame and UIParent then
		self.declineDialog = self.declineDialog or confirmDialog(View.DECLINE_DIALOG, L["APPDESK_DECLINE_TITLE"],
			"APPDESK_DECLINE", icon("APPDESK_DECLINE"), function() View:ConfirmDecline() end,
			function() View.pendingDecline = nil end)
		self.declineDialog.body:SetText(text)
		self.declineDialog:Open()
	end
	return true, text
end

function View:ConfirmDecline()
	local id = self.pendingDecline
	self.pendingDecline = nil
	if self.declineDialog then self.declineDialog:Close() end
	local ok, why = D():Decline(id, true)
	self:Redraw()
	return result(ok, why)
end

-- "Reset" of the reply drops the officer's own saved text: "press, then Confirm".
function View:PressResetReply()
	local d = self.replyDialog
	if not d then return false end
	if not Widgets.Confirmed(d, "reset") then
		d.reset:SetLabel(L["CONFIRM_BUTTON"])
		return "armed"
	end
	D():ResetReply()
	d.edit:SetText(D():ReplyText())
	d.reset:SetLabel(L["APPDESK_REPLY_RESET"])
	return true
end

-- Reply: the default (or the officer's own) text in a box; "Whisper" opens the chat on a whisper with it, the officer sends.
local function buildReply()
	local d = Widgets.Dialog(UIParent, View.REPLY_DIALOG, { width = 520, height = 330 })
	d:SetTitle(L["APPDESK_REPLY_TITLE"])
	d.help = Widgets.Text(d.card, "Small", "text-2", "LEFT")
	d.help:SetWordWrap(true)
	d.help:SetPoint("TOPLEFT", d.card, "TOPLEFT", 24, -64)
	d.help:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -24, -64)
	d.help:SetText(L["APPDESK_REPLY_HELP"])
	d.edit = Widgets.EditBox(d.card, { width = 470, height = 120, maxLetters = D().REPLY_MAX, onChange = function(box)
		d.count:SetText(L["APPDESK_REPLY_COUNT"]:format(#box:GetText(), D().REPLY_MAX))
	end })
	d.edit:SetPoint("TOPLEFT", d.card, "TOPLEFT", 24, -118)
	d.count = Widgets.Text(d.card, "Small", "text-3", "LEFT")
	d.count:SetPoint("TOPLEFT", d.edit, "BOTTOMLEFT", 0, -6)
	d.cancel = Widgets.Button(d.card, { text = L["APP_CANCEL"], style = "text", dense = true, onClick = function() d:Close() end })
	d.reset = Widgets.Button(d.card, { text = L["APPDESK_REPLY_RESET"], style = "text", dense = true, onClick = function()
		View:PressResetReply()
	end })
	d.ok = Widgets.Button(d.card, { text = L["APPDESK_REPLY_SEND"], icon = icon("APPDESK_REPLY_SEND"), style = "filled",
		dense = true, onClick = function() View:ConfirmReply() end })
	d:SetActions({ d.cancel, d.reset, d.ok })
	Widgets.FormKeys({ d.edit }, d.ok)
	return d
end

function View:OpenReply(id)
	local rec = ns.AppInbox:Get(id)
	if not rec then return false, "unknown" end
	self.pendingReply = id
	if CreateFrame and UIParent then
		self.replyDialog = self.replyDialog or buildReply()
		self.replyDialog.edit:SetText(D():ReplyText())
		self.replyDialog.confirmArm = nil
		self.replyDialog.reset:SetLabel(L["APPDESK_REPLY_RESET"])
		self.replyDialog:Open()
	end
	return true
end

-- The text of the box (when the dialog is on screen) goes to the chat box, and is kept as the officer's own text.
function View:ConfirmReply()
	local id = self.pendingReply
	local text = self.replyDialog and self.replyDialog.edit:GetText() or nil
	local ok, why = D():Reply(id, text, true)
	if ok then
		self.pendingReply = nil
		if self.replyDialog then self.replyDialog:Close() end
	end
	return result(ok, why)
end

---------------------------------------------------------------------------------------------------------------------
-- The two tables
---------------------------------------------------------------------------------------------------------------------
local function col(id, key, opts)
	opts.id, opts.title = id, key and L[key] or ""
	return opts
end

local function columns()
	return {
		col("who", "APPDESK_COL_WHO", { flex = 1.1, text = function(r) return r.name end,
			render = function(cell, r)
				local text = r.blocked and (r.name .. "  ·  " .. L["APPDESK_BLOCKED_MARK"]) or r.name
				if r.notes then   -- on the guild's blacklist (GBL-20): the page's icon, the notes in the row's tooltip
					local red, green, blue = Theme.Color("warn")
					text = text .. "  " .. ns.Assets.IconText(ns.Shell.PAGE_ICONS.gblacklist, 16, true, red, green, blue)
				end
				cell:SetText(text)
				Theme.Text(cell, r.blocked and "err" or "text-1")
			end }),
		col("class", "APPDESK_COL_CLASS", { width = 96, text = function(r) return r.class end, token = function() return "text-2" end }),
		col("level", "APPDESK_COL_LEVEL", { width = 56, mono = true, text = function(r) return tostring(r.level) end,
			value = function(r) return r.level end, token = function() return "text-2" end }),
		col("roles", "APPDESK_COL_ROLES", { width = 110, text = function(r) return r.roles end, token = function() return "text-2" end }),
		col("message", "APPDESK_COL_MESSAGE", { flex = 2, sortable = false, text = function(r) return r.cell end,
			token = function() return "text-2" end }),
		col("date", "APPDESK_COL_DATE", { width = 92, mono = true, text = function(r) return r.day end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
		col("status", "APPDESK_COL_STATUS", { width = 130, text = function(r) return r.status end,
			value = function(r) return r.rank end,
			render = function(cell, r)
				local red, green, blue = Theme.Color(r.token)
				cell:SetText(ns.Assets.IconText(r.icon, 14, true, red, green, blue) .. " " .. (r.status or ""))
				Theme.Text(cell, r.token)
			end }),
		col("actions", nil, { width = View.COL_ACTIONS, sortable = false, text = function() return "" end }),
	}
end

-- The buttons of a row and what each does (a click only).
local ACTIONS = {
	whisper = { key = "APPDESK_WHISPER", tip = "APPDESK_WHISPER_TIP",
		run = function(r) return result(D():Whisper(r.id, true)) end },
	invite = { key = "APPDESK_INVITE", tip = "APPDESK_INVITE_TIP",
		run = function(r) return result(D():Invite(r.id, true)) end },
	reply = { key = "APPDESK_REPLY", tip = "APPDESK_REPLY_TIP", run = function(r) return View:OpenReply(r.id) end },
	decline = { key = "APPDESK_DECLINE", tip = "APPDESK_DECLINE_TIP", run = function(r) return View:AskDecline(r.id) end },
	archive = { key = "APPDESK_ARCHIVE", tip = "APPDESK_ARCHIVE_TIP",
		run = function(r)
			local ok, why
			if r.archived then ok, why = D():Unarchive(r.id, true) else ok, why = D():Archive(r.id, true) end
			View:Redraw()
			return result(ok, why)
		end },
	block = { key = "APPDESK_BLOCK", tip = "APPDESK_BLOCK_TIP", run = function(r) return View:AskBlock(r.id) end },
}

-- Which buttons a row shows, and the reason a button is off.
local function state(name, r)
	if name == "decline" then return r.canDecline end
	if name == "archive" then return r.canArchive or r.archived end
	if name == "block" then return not r.blocked end
	if name == "invite" then return r.canInvite end
	return true
end

local function rowSetup(row)
	row.buttons = {}
	for _, name in ipairs(View.BUTTONS) do
		local a = ACTIONS[name]
		local b = Widgets.IconButton(row, { icon = icon(a.key), dense = true, size = View.BUTTON,
			tooltip = function()
				local r = row.data
				local key, tipKey = a.key, a.tip
				if name == "archive" and r and r.archived then key, tipKey = "APPDESK_UNARCHIVE", "APPDESK_UNARCHIVE_TIP" end
				return tip(key, tipKey)
			end,
			onClick = function() if row.data then a.run(row.data) end end })
		row.buttons[name] = b
	end
	Widgets.Tooltip.Attach(row, function(r)
		local d = r.data
		if not d then return nil end
		local lines = { d.name, { text = d.class .. ", " .. L["APPDESK_LEVEL"]:format(d.level) .. (d.roles ~= "" and (", " .. d.roles) or ""),
			token = "text-2" }, { text = d.status, token = d.token } }
		if d.lang then lines[#lines + 1] = { text = L["APPDESK_LANG"]:format(d.lang), token = "text-2" } end
		if d.ilvl then lines[#lines + 1] = { text = L["APPDESK_ILVL"]:format(d.ilvl), token = "text-2" } end
		lines[#lines + 1] = { text = d.message, token = "text-1" }
		if d.notes then
			lines[#lines + 1] = { text = L["VIEW_GBL"], token = "warn" }
			for i, n in ipairs(d.notes) do
				if i > 3 then lines[#lines + 1] = { text = L["GBL_MORE"]:format(#d.notes - 3), token = "text-2" } break end
				lines[#lines + 1] = { text = ("%s, %s: %s"):format(n.by, n.day, (n.text:gsub("|", "||"))), token = "text-1" }
			end
			lines[#lines + 1] = { text = L["GBL_NOBODY"], token = "text-2" }
		end
		return lines
	end, "LEFT")
end

local function rowUpdate(t, row, data)
	local last = t.pos and t.pos[#t.pos]
	local x = last and (last.x + 4) or 0
	for _, name in ipairs(View.BUTTONS) do
		local b = row.buttons[name]
		b:ClearAllPoints()
		b:SetPoint("LEFT", row, "LEFT", x, 0)
		x = x + View.BUTTON
		b:SetShown(state(name, data))
		-- the archive button turns into Unarchive on an archived row (its tooltip says so)
		if name == "archive" then b:SetIcon(icon(data.archived and "APPDESK_UNARCHIVE" or "APPDESK_ARCHIVE")) end
	end
end

local function blockColumns()
	return {
		col("who", "APPDESK_COL_BLOCKED", { flex = 1.2, text = function(r) return r.name end }),
		col("by", "APPDESK_COL_BY", { flex = 1, text = function(r) return r.by end, token = function() return "text-2" end }),
		col("date", "APPDESK_COL_BLOCK_DATE", { width = 110, mono = true, text = function(r) return r.day end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
		col("actions", nil, { width = 130, sortable = false, text = function() return "" end }),
	}
end

local function blockSetup(row)
	row.unblock = Widgets.Button(row, { text = L["APPDESK_UNBLOCK"], icon = icon("APPDESK_UNBLOCK"), style = "text",
		height = Widgets.HEIGHT.small, onClick = function()
			if row.data then
				local ok, why = D():Unblock(row.data.who, true)
				View:Redraw()
				result(ok, why)
			end
		end })
	Widgets.Tooltip.Attach(row.unblock, function() return tip("APPDESK_UNBLOCK", "APPDESK_UNBLOCK_TIP") end, "LEFT")
end

local function blockUpdate(t, row)
	local last = t.pos and t.pos[#t.pos]
	row.unblock:ClearAllPoints()
	row.unblock:SetPoint("LEFT", row, "LEFT", last and (last.x + 4) or 0, 0)
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function chips()
	local c = D().Counts()
	local out = {}
	for _, id in ipairs(D().FILTERS) do
		out[#out + 1] = { id = id, text = L["APPDESK_F_" .. id:upper()]:format(c[id]) }
	end
	out[#out + 1] = { id = "blocked", text = L["APPDESK_F_BLOCKED"]:format(#D().BlockedRows()) }
	return out
end

function View:Redraw(officers)
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	local search = officers and officers.search or self.search or ""
	self.search = search
	f.tabs:SetItems(chips(), self.filter)
	local onBlocked = self.filter == "blocked"
	f.table:SetShown(not onBlocked)
	f.blocked:SetShown(onBlocked)
	f.help:SetText(L[onBlocked and "APPDESK_BLOCKED_HELP" or "APPDESK_HELP"])
	if onBlocked then
		self.rows = D().BlockedRows()
		f.blocked:SetData(self.rows, true)
		f.count:SetText(L["APPDESK_BLOCKED_COUNT"]:format(#self.rows))
	else
		self.rows = D().Rows(self.filter, search)
		f.table:SetEmptyText(L["APPDESK_EMPTY_" .. self.filter:upper()])
		f.table:SetData(self.rows, true)
		f.count:SetText(L["APPDESK_COUNT"]:format(#self.rows))
	end
end

local function build(f, officers)
	View.frame = f
	f.help = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.help:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.help:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.help:SetWordWrap(true)
	f.tabs = Widgets.ChipRow(f, function(id)
		View.filter = id
		View:Redraw(officers)
	end)
	f.tabs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -officers.FILTER_HEIGHT)
	f.tabs:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 8, maxPool = 30,
		memory = "officers.applications", sort = { id = "date", desc = true }, emptyIcon = "assignment",
		emptyText = L["APPDESK_EMPTY_OPEN"], rowSetup = rowSetup,
		rowUpdate = function(row, data) rowUpdate(f.table, row, data) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2 * officers.FILTER_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.blocked = Widgets.DataTable(f, blockColumns(), { rowHeight = 36, pool = 8, maxPool = 30, memory = "officers.blocked",
		sort = { id = "date", desc = true }, emptyIcon = "block", emptyText = L["APPDESK_EMPTY_BLOCKED"],
		rowSetup = blockSetup, rowUpdate = function(row) blockUpdate(f.blocked, row) end })
	f.blocked:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2 * officers.FILTER_HEIGHT)
	f.blocked:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.blocked:Hide()
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 2)
end

function View.Visible() return D() ~= nil and D().CanSee() end

if ns.OfficersView and ns.AppDesk then
	ns.OfficersView.AddPage(View.PAGE, { label = L["OFF_PAGE_APPLICATIONS"], order = 15, build = build,
		refresh = function(f, officers) View:Redraw(officers) end, visible = View.Visible })
end

if ns.addon then
	ns.addon.AppDeskView = View
	if ns.Bus then
		ns.Bus:On("APPINBOX_CHANGED", function() if ns.OfficersView then ns.OfficersView:Changed() end end)
		ns.Bus:On("APPINBOX_BLOCKS", function() if ns.OfficersView then ns.OfficersView:Changed() end end)
		ns.Bus:On("STORE_CHANGED", function(set)
			if (set == "gapp" or set == "gblock") and ns.OfficersView then ns.OfficersView:Changed() end
		end)
		ns.Bus:On("GUILD_BLACKLIST_CHANGED", function()
			if View.frame and View.frame:IsVisible() and ns.OfficersView then ns.OfficersView:Changed() end
		end)
		ns.Bus:On("ROLE_CHANGED", function()
			if not View.Visible() then
				for _, d in ipairs({ View.blockDialog, View.declineDialog, View.replyDialog }) do if d then d:Close() end end
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.pendingDecline, View.pendingReply = nil, nil
			if ns.AppDesk then ns.AppDesk:CancelBlock() end
			for _, d in ipairs({ View.blockDialog, View.declineDialog, View.replyDialog }) do if d then d:Close() end end
		end)
	end
end
