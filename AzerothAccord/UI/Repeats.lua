-- RepeatsView: "Templates and repeats", the last page of the destination Events (SPEC-04 §10.1) (M32.10; SPEC-30 §3.4, §9.1, §9.6; EVT-21, EVT-22, EVT-53).
-- Lua 5.1. The page is there only while the switch `schedule` is on, on the new sync engine, for who may make official events (officers and the
-- chosen ranks, GuildEvents.CanOfficial). The data: Data/GuildEvents.lua, "Repeats and templates".
--
-- One table of the guild's templates and repeats: type, name, when (a template: its start or nothing; a repeat: "Every Thursday, 20:30"), until
-- (the last day of a repeat), and the icons of each row with their tooltip (EVT-53): a template *Create event* (the form of a new event, filled in),
-- *Edit*, *Delete*; a repeat *Edit*, *Go on* (two weeks before its last day: a new repeat from the next evening, as long as this one) and *End the
-- repeat* (no evening after today; the evenings that had answers are cancelled). A click on a row edits it. *New template* and *New repeat* above
-- the table. The form (UI/ScheduleForm.lua) takes the place of the table while it is open, on this page. Nothing is sent by looking at it.
--   View.Visible(), View.Rows(), View.Actions(row), View.WhenText(rec), View:Open(id?), :Do(action, row), :Saved(id), :ShowList(), :Draw()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.RepeatsView, ns.modules = View, ns.modules or {}
ns.modules.RepeatsView = View

local L, Widgets = ns.L, ns.Widgets
local ipairs = ipairs
local DAY = 86400
local V, FM = ns.ScheduleView, ns.ScheduleFormModel

View.ROW_HEIGHT = 36
View.PAD = 16
View.BUTTON = 28          -- the icons of a row
View.ACTIONS = 3          -- at most three on a row
View.selected = nil       -- the id of the row that a notice opened
View.message = nil        -- { text, token } in the foot line

local function GE() return ns.GuildEvents end
local escape = V.Escape
local function Form() return ns.ScheduleForm end

function View.Visible() return V.Enabled() and GE().CanOfficial() == true end

---------------------------------------------------------------------------------------------------------------------
-- What is shown (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- "20:30", "-" for a template without a start; "Every Thursday, 20:30" for a repeat.
function View.WhenText(rec)
	if rec.id:sub(1, 2) == "R:" then return FM.RepeatText(rec.b, rec.h, rec.e) end
	return rec.h and FM.HHMM(rec.h) or "-"
end

-- { id, kind = "template" | "repeat", rec, title, when, last (a day number or nil), ending (a repeat ends in two weeks), ended }.
function View.Rows()
	local out = {}
	if not View.Visible() then return out end
	local d = GE().Today()
	for _, t in ipairs(GE():Templates()) do out[#out + 1] = { id = t.id, kind = "template", rec = t, title = t.n, when = View.WhenText(t) } end
	for _, r in ipairs(GE():Repeats()) do
		out[#out + 1] = { id = r.id, kind = "repeat", rec = r, title = r.n, when = View.WhenText(r), last = r.u, ending = r.u - d <= GE().ENDING, ended = r.u <= d }
	end
	return out
end

-- The icons of a row, in their order: { { id, key = the text key of the icon and the tooltip, tip, enabled, why } }.
function View.Actions(r)
	local function one(id, key, tip, enabled, why) return { id = id, key = key, tip = tip and L[tip], enabled = enabled ~= false, why = why and L[why] } end
	if r.kind == "template" then
		return { one("use", "EVENTS_CREATE", "RPT_USE_TIP"), one("edit", "RPT_EDIT", "RPT_EDIT_TEMPLATE_TIP"), one("delete", "RPT_DELETE", "RPT_DELETE_TIP") }
	end
	return { one("edit", "RPT_EDIT", "RPT_EDIT_TIP"), one("goon", "RPT_GO_ON", "RPT_GO_ON_TIP", r.ending, "RPT_NO_GO_ON"),
		one("end", "RPT_END", "RPT_END_TIP", not r.ended, "RPT_NO_END") }
end

function View.Tip(r)
	local out = { escape(r.title), { text = L[r.kind == "template" and "RPT_TEMPLATE" or "RPT_REPEAT"], token = "text-2" } }
	if r.kind == "repeat" then
		out[#out + 1] = r.when
		out[#out + 1] = L["RPT_FROM_TO"]:format(ns.Dates.UtcDay(r.rec.b * DAY), ns.Dates.UtcDay(r.rec.u * DAY))
		out[#out + 1] = { text = L["RPT_SHOWS"]:format(r.rec.a), token = "text-2" }
	elseif r.rec.h then out[#out + 1] = r.when end
	out[#out + 1] = { text = L["EVT_BY"]:format(escape((V.Who(GE().Key(r.id).creator)))), token = "text-3" }
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Shown() return self.frame ~= nil and self.frame:IsVisible() and View.Visible() end
function View:Refresh() if self:Shown() then self:Draw() end end

function View:Open(id)
	if not View.Visible() or not ns.Shell then return false end
	self.selected, self.message = id, nil
	local shown = ns.Shell:OpenView("repeats") and true or false
	self:Refresh()
	return shown
end

function View:ShowList() self:Refresh() end

-- After the form saved: the list, with the row chosen and the word that it is saved.
function View:Saved(id)
	self.selected, self.message = id, { text = L["RPTF_SAVED"], token = "ok" }
	ns.Shell:OpenView("repeats")
	self:Refresh()
end

local function say(text, token) View.message = { text = text, token = token or "ok" } View:Refresh() end

function View:Do(id, r)
	if not r then return false end
	self.selected = r.id
	if id == "use" then   -- a new event with the template's content: the day is still to choose
		local ok, why = Form():Open({ mode = "new", kind = "o" })
		if not ok then say(FM.Text(why), "warn") return false end
		FM.ApplyTemplate(Form().draft, r.id)
		V:Draw()
		return true
	elseif id == "edit" then
		local ok, why = Form():Open({ mode = r.kind, id = r.id })
		if not ok then say(FM.Text(why), "warn") end
		return ok
	elseif id == "delete" then
		return ns.ScheduleDialogs:Ask({ title = L["RPT_ASK_DELETE"], text = L["RPT_ASK_DELETE_TEXT"], confirm = L["RPT_DELETE"], onConfirm = function()
			local rec, why = GE():DeleteTemplate(r.id)
			if not rec then return (FM.Text(why)) end
			say(L["RPT_DELETED"])
		end })
	elseif id == "goon" then
		local rec, why = GE():GoOn(r.id)
		if not rec then say(FM.Text(why), "warn") return false end
		self.selected = rec.id
		say(L["RPT_GONE_ON"]:format(ns.Dates.UtcDay(rec.u * DAY)))
		return true
	elseif id == "end" then
		return ns.ScheduleDialogs:Ask({ title = L["RPT_ASK_END"], text = L["RPT_ASK_END_TEXT"], confirm = L["RPT_END"], onConfirm = function()
			local rec, why = GE():EndRepeat(r.id)
			if not rec then return (FM.Text(why)) end
			say(L["RPT_ENDED"])
		end })
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function col(id, key, opts)
	opts.id, opts.title = id, L[key]
	return opts
end

local function columns(narrow)
	return {
		col("type", "RALLY_COL_KIND", { width = narrow and 44 or 120, text = function(r) return L[r.kind == "template" and "RPT_TEMPLATE" or "RPT_REPEAT"] end,
			render = function(cell, r)
				local key = r.kind == "template" and "RPT_NEW_TEMPLATE" or "RPT_NEW_REPEAT"
				V.Marked(cell, ns.Assets.ActionIcon(key), narrow and "" or L[r.kind == "template" and "RPT_TEMPLATE" or "RPT_REPEAT"], "text-2")
			end }),
		col("title", "EVENTS_COL_TITLE", { flex = 1.3, text = function(r) return escape(r.title) end, value = function(r) return r.title end }),
		col("when", "EVENTS_COL_WHEN", { flex = 1.4, text = function(r) return r.when end, value = function(r) return r.rec.h or -1 end,
			token = function() return "text-2" end }),
		col("last", "RPT_COL_LAST", { width = narrow and 92 or 110, mono = true, text = function(r) return r.last and ns.Dates.UtcDay(r.last * DAY) or "-" end,
			value = function(r) return r.last or 0 end, token = function(r) return r.ending and not r.ended and "warn" or "text-2" end }),
		col("actions", "RPT_COL_ACTIONS", { width = View.ACTIONS * (View.BUTTON + 4) + 8, text = function() return "" end, sortable = false }),
	}
end

local function setupRow(row)
	row.acts = {}
	for i = 1, View.ACTIONS do
		local b = Widgets.IconButton(row, { icon = "edit", size = View.BUTTON, onClick = function(self) if row.data and self.action then View:Do(self.action.id, row.data) end end })
		b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
		Widgets.Tooltip.Attach(b, function()
			local a = b.action
			if not a then return nil end
			local tip = { L[a.key] }
			if a.tip then tip[#tip + 1] = { text = a.tip, token = "text-2" } end
			if not a.enabled and a.why then tip[#tip + 1] = { text = a.why, token = "warn" } end
			return tip
		end, "BOTTOM")
		row.acts[i] = b
	end
end

-- The icons of the row, in the column of the actions.
local function updateRow(row, r)
	local t = View.frame and View.frame.table
	local x = 8
	for i, c in ipairs(t and t.pos and t.columns or {}) do if c.id == "actions" and t.pos[i] then x = t.pos[i].x end end
	local list = View.Actions(r)
	for i, b in ipairs(row.acts) do
		local a = list[i]
		b.action = a
		b:SetShown(a ~= nil)
		if a then
			b:SetIcon(ns.Assets.ActionIcon(a.key))
			b:SetEnabled(a.enabled)
			b:ClearAllPoints()
			b:SetPoint("LEFT", row, "LEFT", x + (i - 1) * (View.BUTTON + 4), 0)
		end
	end
end

local function narrowOf(f) return V.Narrow(f:GetWidth()) end

function View.Build(f)
	View.frame = f
	local main = Widgets.Card(f, {})
	main:SetAllPoints(f)
	f.main = main
	f.intro = Widgets.Text(main, "Small", "text-2", "LEFT")
	f.intro:SetWordWrap(false)
	f.intro.tipsWhenCut = true
	f.intro:SetText(L["RPT_INTRO"])
	f.newTemplate = Widgets.Button(main, { icon = ns.Assets.ActionIcon("RPT_NEW_TEMPLATE"), text = L["RPT_NEW_TEMPLATE"], style = "tonal", dense = true,
		onClick = function() local ok, why = Form():Open({ mode = "template" }) if not ok then say(FM.Text(why), "warn") end end })
	f.newRepeat = Widgets.Button(main, { icon = ns.Assets.ActionIcon("RPT_NEW_REPEAT"), text = L["RPT_NEW_REPEAT"], style = "filled", dense = true,
		onClick = function() local ok, why = Form():Open({ mode = "repeat" }) if not ok then say(FM.Text(why), "warn") end end })
	f.narrow = narrowOf(f)
	f.table = Widgets.DataTable(main, columns(f.narrow), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40, memory = "groups.repeats",
		sort = { id = "title", desc = false }, emptyIcon = ns.Assets.ActionIcon("RPT_NEW_REPEAT"), emptyText = L["RPT_EMPTY"], rowSetup = setupRow,
		rowUpdate = updateRow, rowTip = View.Tip, isSelected = function(r) return r.id == View.selected end,
		onRowClick = function(r) View:Do("edit", r) end })
	f.foot = Widgets.Text(main, "Small", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", View.PAD, 12)
	f.foot:SetPoint("RIGHT", main, "RIGHT", -View.PAD, 0)
	f.foot:SetWordWrap(false)
	f.foot.tipsWhenCut = true
	f:SetScript("OnShow", function() View:Refresh() end)
	f:HookScript("OnSizeChanged", function() if f:IsVisible() then View:Draw() end end)
	View:Refresh()
end

function View:Draw()
	local f = self.frame
	if not (f and f.foot and self:Shown()) then return end
	local F = Form()
	if F.draft and FM.IsPlan(F.draft) then   -- the form of a template or a repeat takes the place of the table
		f.main:SetShown(false)
		F:Draw(f)
		return
	end
	if F.frame and F.frame:GetParent() == f then F.frame:SetShown(false) end
	f.main:SetShown(true)
	local width = f:GetWidth() or 0
	if width < 100 then width = 900 end
	local narrow = narrowOf(f)
	if narrow ~= f.narrow then f.narrow = narrow f.table:SetColumns(columns(narrow)) end
	local items = { f.newTemplate, f.newRepeat }
	f.newTemplate:SetEnabled(#GE():Templates() < GE().TEMPLATES_MAX)
	local tools = Widgets.Flow(f.main, items, width - 2 * View.PAD, 32, 8, View.PAD, View.PAD)
	f.intro:ClearAllPoints()
	f.intro:SetPoint("TOPLEFT", f.main, "TOPLEFT", View.PAD, -(View.PAD + tools + 8))
	f.intro:SetPoint("RIGHT", f.main, "RIGHT", -View.PAD, 0)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.main, "TOPLEFT", View.PAD, -(View.PAD + tools + 30))
	f.table:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -View.PAD, 34)
	local rows = View.Rows()
	self.rows = rows
	f.table:SetData(rows, true)
	local m, nt, nr = self.message, 0, 0
	for _, r in ipairs(rows) do if r.kind == "template" then nt = nt + 1 else nr = nr + 1 end end
	Widgets.Say(f.foot, m and m.text or L["RPT_FOOT"]:format(nt, GE().TEMPLATES_MAX, nr), m and m.token or "text-3")
end

if ns.Shell then
	ns.Shell:RegisterView("repeats", { label = L["VIEW_REPEATS"], order = 53, dest = "groups", visible = View.Visible,
		build = function(f) View.Build(f) end, redraw = function() View:Refresh() end })
end

if ns.addon then
	ns.addon.RepeatsView = View
	if ns.Bus then
		for _, event in ipairs({ "GUILD_EVENTS_CHANGED", "ROSTER_UPDATED" }) do ns.Bus:On(event, function() View:Refresh() end) end
		ns.Bus:On("GUILD_CHANGED", function() View.selected, View.message = nil, nil end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("repeat", function(id) if ns.RepeatsView then ns.RepeatsView:Open(id) end end)
