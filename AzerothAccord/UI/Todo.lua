-- TodoView: "To-do", a page of the Personal destination (M19.14; SPEC-23 §2.11; SPEC-10 Q181, Q186, Q190, Q191, Q201;
-- ui-style §9.9, §9.11). Lua 5.1. Modes in a side menu, as Progress and Over time:
--   Tasks      the player's own list (Data/Todo.lua): a tick box, the task, who it is for (a character or the account)
--              and its date ("today" and "past" said in words, in the warning colour). Add opens a form above the table:
--              the task, the character, the date (optional), Save and Cancel. A click on the box ticks or unticks; a
--              click on the row selects it: Edit and Remove (a second click confirms). The chip "Show done" lists the
--              ticked ones too. The search filters by task and character.
--   Reminders  what Accord reminds of, from the characters' data: full bags, a character away, mail about to go, a raid
--              lockout about to reset. Every one is listed, also those whose notices are off in the Settings.
-- Nothing here is sent (SPEC-23 PER-01). The demo shows invented rows and changes nothing (PER-08).
--   View.DueText(e, today), .TaskWho(e), .ReminderLine(r, t)
--   View:SetMode(id), :ShowDone(on), :SetSearch(text), :Rows(), :Select(id), :Tick(id), :Open(mode), :OpenForm({ id? }),
--   :SetField(field, value), :Save(), :CancelForm(), :PressEdit(), :PressRemove()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.TodoView, ns.modules = View, ns.modules or {}
ns.modules.TodoView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, max, lower, floor = type, ipairs, tostring, math.max, string.lower, math.floor

View.ROW_HEIGHT = 32
View.BAR_HEIGHT = 40
View.FORM_HEIGHT = 140
View.FOOT_HEIGHT = 40
View.MENU_GAP = 12
View.CARD_PAD = 14
View.NARROW_WIDTH = 700
View.ICON = "checklist"
View.MODES = { "tasks", "reminders" }
View.MODE_LABEL = { tasks = "TODO_MODE_TASKS", reminders = "TODO_MODE_REMINDERS" }
View.MODE_ICON = { tasks = "checklist", reminders = "notifications" }
-- the icon of each kind of reminder (docs/specs/ui-icons.md, prefix `reminder`)
View.KIND_ICON = { bags = "shopping_bag", idle = "event_busy", mail = "inbox", lockout = "lock" }
View.KIND_LABEL = { bags = "TODO_KIND_BAGS", idle = "TODO_KIND_IDLE", mail = "TODO_KIND_MAIL",
	lockout = "TODO_KIND_LOCKOUT" }
View.ACCOUNT = "account"    -- the choice "the whole account" of the form

View.mode = "tasks"
View.showDone = false
View.search = ""
View.selected = nil
View.armed = nil            -- "remove": the first click was made
View.form = nil             -- { id?, text, char, due, error? } while the form is open

local function T() return ns.Todo end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end
local function today() return ns.Compat.ServerDay() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- The date of a task, in words when it is today or past (never by colour alone): text, colour token.
function View.DueText(e, day)
	if not (e and e.due) then return "-", "text-3" end
	local text = ns.Dates.Ymd(e.due)
	if e.done then return text, "text-3" end
	day = day or today()
	if e.due == day then return L["TODO_DUE_TODAY"]:format(text), "warn" end
	if e.due < day then return L["TODO_DUE_PAST"]:format(text), "warn" end
	return text, "text-2"
end

function View.TaskWho(e)
	if not e.c then return L["TODO_ACCOUNT"] end
	local name = escape(e.char or "?")
	if e.hidden then name = name .. " " .. L["MYCH_HIDDEN_MARK"] end
	return name
end

function View.ReminderLine(r, t)
	local key, args = T().ReminderText(r, t)
	return L[key]:format(unpack(args))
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

function View:SetMode(id)
	if not self.MODE_LABEL[id] or id == self.mode then return false end
	self.mode, self.armed = id, nil
	self:Redraw()
	return true
end

function View:ShowDone(on)
	self.showDone = on and true or false
	self:Redraw()
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

function View:Rows()
	if not (T() and (T().Enabled() or demo())) then return {} end
	local tasks = self.mode == "tasks"
	local all
	if tasks then all = T():List({ done = self.showDone }) else all = T():Reminders() end
	local needle = Fold(self.search or "")
	if needle == "" then return all end
	local out = {}
	for _, r in ipairs(all) do
		local text = tasks and (r.t .. " " .. View.TaskWho(r)) or View.ReminderLine(r)
		if Fold(text):find(needle, 1, true) then out[#out + 1] = r end
	end
	return out
end

local function selectedRow()
	if View.mode ~= "tasks" then return nil end
	for _, r in ipairs(View.rows or {}) do if r.id == View.selected then return r end end
	return nil
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.armed = id, nil end
	self:Redraw()
end

-- The tick box of a task.
function View:Tick(id)
	if not T() or demo() then return false end
	local e = T():Get(id)
	if not e then return false end
	local ok = T():SetDone(id, not e.done)
	self:Redraw()
	return ok == true
end

-- Opens the page, on one mode when given (a notice opens it so).
function View:Open(mode)
	if not (T() and T().Enabled() and ns.Shell) then return false end
	if mode and self.MODE_LABEL[mode] then self.mode = mode end
	local shown = ns.Shell:OpenView("todo") and true or false
	self:Redraw()
	return shown
end

function View:OpenForm(spec)
	spec = type(spec) == "table" and spec or {}
	if not (T() and T().Enabled()) or demo() then return false end
	if spec.id then
		local e = T():Get(spec.id)
		if not e then return false end
		self.form = { id = e.id, text = e.t, char = e.c or View.ACCOUNT, due = e.due and ns.Dates.IsoDay(e.due) or "" }
	else
		self.form = { text = "", char = View.ACCOUNT, due = "" }
	end
	self.armed = nil
	local shown = self:Open("tasks")
	local f = self.frame
	if f and f.text then f.text:SetFocus() end
	return shown
end

function View:SetField(field, value)
	local form = self.form
	if not form or (field ~= "text" and field ~= "char" and field ~= "due") then return end
	form[field] = type(value) == "string" and value or ""
	form.error = nil
	self:PaintCounter()
end

function View:CancelForm()
	self.form = nil
	self:Redraw()
end

-- Save: a new task, or the changes of the one edited. Returns true, or false plus the reason of Data/Todo.lua.
function View:Save()
	local form = self.form
	if not form then return false end
	local fields = { text = form.text, due = form.due, char = form.char ~= View.ACCOUNT and form.char or nil }
	local ok, why
	if form.id then
		ok, why = T():Edit(form.id, fields)
	else
		ok, why = T():Add(fields)
		if ok then self.selected = ok.id end
	end
	if ok then self.form = nil else form.error = why end
	self:Redraw()
	return ok and true or false, why
end

function View:PressEdit()
	local row = selectedRow()
	if not row or row.demo then return false end
	return self:OpenForm({ id = row.id })
end

-- Remove: the first click asks, the second removes the task.
function View:PressRemove()
	local row = selectedRow()
	if not row or row.demo then return false, "missing" end
	if self.armed ~= "remove" then
		self.armed = "remove"
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local ok, why = T():Remove(row.id)
	if ok then self.selected = nil end
	self:Redraw()
	return ok, why
end

View.ERRORS = { empty = "TODO_ERR_TEXT", long = "TODO_ERR_LONG", date = "TODO_ERR_DATE", past = "TODO_ERR_PAST",
	char = "TODO_ERR_CHAR", full = "TODO_ERR_FULL", readonly = "TODO_ERR_READONLY", demo = "TODO_ERR_DEMO",
	missing = "TODO_ERR_MISSING" }

function View.ErrorText(why)
	local key = View.ERRORS[why]
	if not key then return nil end
	if why == "full" then return L[key]:format(T().MAX) end
	if why == "long" then return L[key]:format(T().TEXT_MAX) end
	return L[key]
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function col(id, key, opts)
	opts.id, opts.title = id, key and L[key] or ""
	return opts
end

local function taskColumns()
	return {
		col("done", nil, { width = 40, sortable = false, text = function() return "" end,
			value = function(r) return r.done and 1 or 0 end,
			render = function(cell, r)   -- the cell is empty: the tick box of the row lies over it
				cell:SetText("")
				local row = cell:GetParent()
				if row.tick then
					local done = r.done ~= nil
					row.tick.mark:SetShown(done)
					row.tick.fill:SetShown(done)
					row.tick.ring:SetShown(not done)
				end
			end }),
		col("text", "TODO_COL_TASK", { flex = 1, text = function(r) return escape(r.t) end,
			value = function(r) return lower(r.t or "") end, token = function(r) return r.done and "text-3" or "text-1" end }),
		col("who", "TODO_COL_WHO", { width = 200, text = View.TaskWho, value = function(r) return lower(View.TaskWho(r)) end,
			render = function(cell, r)
				cell:SetText(View.TaskWho(r))
				if r.c then Widgets.PaintName(cell, r.classFile) else Theme.Text(cell, "text-2") end
			end }),
		col("due", "TODO_COL_DUE", { width = 150, mono = true, text = function(r) return (View.DueText(r)) end,
			value = function(r) return r.due end, token = function(r) return select(2, View.DueText(r)) end }),
	}
end

local function reminderColumns()
	return {
		col("reminder", "TODO_COL_REMINDER", { flex = 1,
			text = function(r) return ns.Assets.SurfaceIconText(View.KIND_ICON[r.kind], 16) .. "  " .. View.ReminderLine(r) end,
			value = function(r) return lower(View.ReminderLine(r)) end, token = function() return "text-1" end }),
		col("char", "TODO_COL_WHO", { width = 200, text = function(r) return escape(r.char or "?") end,
			value = function(r) return lower(r.char or "") end,
			render = function(cell, r)
				cell:SetText(escape(r.char or "?"))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("kind", "TODO_COL_KIND", { width = 140, text = function(r) return L[View.KIND_LABEL[r.kind]] end,
			value = function(r) return lower(L[View.KIND_LABEL[r.kind]]) end, token = function() return "text-2" end }),
	}
end

-- A tick box at the start of every task row: the flat box of a checkbox (ui-style §9.6): an outline, and when the task
-- is done a fill in control-active with the check on it.
local function taskRow(row)
	local box = CreateFrame("Button", nil, row)
	box:SetSize(Widgets.CHECK_CHIP.box, Widgets.CHECK_CHIP.box)
	box:SetPoint("LEFT", row, "LEFT", 14, 0)
	box.fill = Theme.Flat(box, "control-active")
	box.fill:SetAllPoints(box)
	box.fill:Hide()
	box.ring = Theme.Outline(box, "text-3", { points = 2 })
	box.ring:SetAllPoints(box)
	box.mark = Widgets.Icon(box, "check", Widgets.CHECK_CHIP.tick, "surface-1", "OVERLAY")
	box.mark:SetPoint("CENTER", box, "CENTER", 0, 0)
	box.mark:Hide()
	box:SetScript("OnClick", function() if row.data then View:Tick(row.data.id) end end)
	box:SetScript("OnEnter", function(self)
		Theme.Tint(self.ring, "text-2")   -- the outline of a checkbox under the mouse
		if row.data then
			Widgets.Tooltip.Show(self, { L[row.data.done and "TODO_TICK_UNDO" or "TODO_TICK"] }, "RIGHT")
		end
	end)
	box:SetScript("OnLeave", function(self) Theme.Tint(self.ring, "text-3") Widgets.Tooltip.Hide() end)
	row.tick = box
end

-- The characters of the form: the whole account, then the visible ones (and the one the task is for, if hidden).
function View.Choices(selected)
	local out = { { id = View.ACCOUNT, text = L["TODO_ACCOUNT"] } }
	local R = ns.Characters
	local known = false
	for _, c in ipairs(R and R:List() or {}) do
		out[#out + 1] = { id = c.guid, text = escape(c.name or "?"), classFile = c.classFile }
		known = known or c.guid == selected
	end
	local c = not known and selected and ns.Todo and ns.Todo:Who(selected)   -- also one restored from a backup
	if c then out[#out + 1] = { id = c.guid, text = escape(c.name or "?"), classFile = c.classFile } end
	return out
end

function View:PaintCounter()
	local f = self.frame
	if not (f and f.counter and self.form) then return end
	local n = #(T().CleanText(self.form.text))
	f.counter:SetText(("%d/%d"):format(n, T().TEXT_MAX))
	Theme.Text(f.counter, n > T().TEXT_MAX and "err" or "text-3")
end

local function buildForm(f, body)
	local form = CreateFrame("Frame", nil, body)
	form:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -View.BAR_HEIGHT)
	form:SetPoint("RIGHT", body, "RIGHT", 0, 0)
	form:SetHeight(View.FORM_HEIGHT - 8)
	form.parts = Theme.Panel(form, { radius = "medium", fill = "surface-2", border = false })
	f.text = Widgets.EditBox(form, { dense = true, placeholder = L["TODO_TEXT_HINT"],
		onChange = function(text, user) if user then View:SetField("text", text) end end })
	f.text:SetPoint("TOPLEFT", form, "TOPLEFT", 12, -12)
	f.text:SetPoint("RIGHT", form, "RIGHT", -72, 0)
	f.counter = Widgets.Text(form, "Small", "text-3", "LEFT")
	f.counter:SetPoint("LEFT", f.text, "RIGHT", 8, 0)
	f.who = Widgets.Select(form, { width = 220, onSelect = function(id) View:SetField("char", id) end })
	f.who:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -8)
	f.due = Widgets.EditBox(form, { width = 160, dense = true, maxLetters = 10, placeholder = L["TODO_DUE_HINT"],
		onChange = function(text, user) if user then View:SetField("due", text) end end })
	f.due:SetPoint("LEFT", f.who, "RIGHT", 8, 0)
	f.save = Widgets.Button(form, { icon = ns.Assets.ActionIcon("TODO_SAVE"), text = L["TODO_SAVE"], style = "filled",
		dense = true, onClick = function() View:Save() end })
	f.save:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -8)
	f.cancel = Widgets.Button(form, { text = L["TODO_CANCEL"], style = "text", dense = true,
		onClick = function() View:CancelForm() end })
	f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
	f.formError = Widgets.Text(form, "Small", "err", "LEFT")
	f.formError:SetPoint("LEFT", f.cancel, "RIGHT", 12, 0)
	f.formError:SetPoint("RIGHT", form, "RIGHT", -12, 0)
	f.formError:SetWordWrap(false)
	Widgets.FormKeys({ f.text, f.due }, f.save)
	return form
end

-- The modes as rows of the menu of pages (Shell:DrawMenu, issue #755) or of the page's own, and the open one.
function View:Sections()
	local items = {}
	for i, id in ipairs(View.MODES) do items[i] = { id = id, text = L[View.MODE_LABEL[id]], icon = View.MODE_ICON[id] } end
	return items, self.mode
end

function View.build(f)
	View.frame = f
	f.modes = Widgets.SideMenu(f, function(id) View:SetMode(id) end)
	f.modes:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.modes:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.modes, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	local body = CreateFrame("Frame", nil, f.card)
	body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
	body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
	f.body = body
	f.intro = Widgets.Text(body, "Body", "text-2", "LEFT")
	f.intro:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -8)
	f.intro:SetWordWrap(false)
	f.add = Widgets.Button(body, { icon = ns.Assets.ActionIcon("TODO_NEW"), text = L["TODO_NEW"], style = "tonal",
		dense = true, onClick = function() View:OpenForm({}) end })
	f.add:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
	f.done = Widgets.Chip(body, { text = L["TODO_SHOW_DONE"], icon = ns.Assets.ActionIcon("TODO_SHOW_DONE"),
		onClick = function() View:ShowDone(not View.showDone) end })
	f.done:SetPoint("RIGHT", f.add, "LEFT", -8, 0)
	f.formFrame = buildForm(f, body)
	f.table = Widgets.DataTable(body, taskColumns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.todo.tasks", rowSetup = taskRow,
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end })
	f.reminders = Widgets.DataTable(body, reminderColumns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.todo.reminders" })
	f.reminders:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -View.BAR_HEIGHT)
	f.reminders:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.remove = Widgets.Button(body, { icon = ns.Assets.ActionIcon("TODO_REMOVE"), text = L["TODO_REMOVE"], style = "text",
		dense = true, onClick = function() View:PressRemove() end })
	f.remove:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 4)
	f.edit = Widgets.Button(body, { icon = ns.Assets.ActionIcon("TODO_EDIT"), text = L["TODO_EDIT"], style = "tonal",
		dense = true, onClick = function() View:PressEdit() end })
	f.edit:SetPoint("RIGHT", f.remove, "LEFT", -8, 0)
	f.note = Widgets.Text(body, "Small", "text-3", "LEFT")
	f.note:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, 12)
	f.note:SetPoint("RIGHT", f.edit, "LEFT", -12, 0)
	f.note:SetWordWrap(false)
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f:HookScript("OnSizeChanged", function() View.Layout(f) end)
end

function View.Layout(f)
	ns.Shell.OwnMenu(f, f.modes, f.card, View.MENU_GAP, View.NARROW_WIDTH)
end

function View.refresh(f)
	View.Layout(f)
	if not f.viewsAtSide then f.modes:SetItems(View:Sections()) end
	local tasks, isDemo = View.mode == "tasks", demo()
	local list = View:Rows()
	View.rows = list
	local row = selectedRow()
	if tasks and not row then View.selected, View.armed = nil, nil end
	if isDemo then View.form = nil end
	local form = tasks and View.form or nil
	f.intro:SetText(L[tasks and "TODO_PRIVATE" or "TODO_REMINDERS_INTRO"])
	f.intro:ClearAllPoints()
	f.intro:SetPoint("TOPLEFT", f.body, "TOPLEFT", 4, -8)
	f.intro:SetPoint("RIGHT", tasks and f.done or f.body, tasks and "LEFT" or "RIGHT", -12, 0)
	f.done:SetShown(tasks)
	f.done:SetSelected(View.showDone)
	f.add:SetShown(tasks and not isDemo and form == nil)
	f.formFrame:SetShown(form ~= nil)
	local top = View.BAR_HEIGHT + (form and View.FORM_HEIGHT or 0)
	if form then
		if f.text:GetText() ~= form.text then f.text:SetText(form.text) end
		if f.due:GetText() ~= form.due then f.due:SetText(form.due) end
		f.who:SetChoices(View.Choices(form.char ~= View.ACCOUNT and form.char or nil))
		f.who:Select(form.char, true)
		f.formError:SetText(View.ErrorText(form.error) or "")
		View:PaintCounter()
	end
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -top)
	f.table:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	local empty = #list == 0
	f.table:SetShown(tasks and not empty)
	f.reminders:SetShown(not tasks and not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords(View.MODE_ICON[View.mode]))
	f.emptyIcon:ClearAllPoints()
	f.emptyIcon:SetPoint("TOP", f.body, "TOP", 0, -top - 48)
	if empty then
		local key = tasks and "TODO_EMPTY" or "TODO_REM_EMPTY"
		if View.search ~= "" then key = "TODO_NO_MATCH" end
		f.empty:SetText(L[key])
	end
	if tasks then f.table:SetData(list, true) else f.reminders:SetData(list, true) end
	local actions = row ~= nil and not row.demo
	f.edit:SetShown(actions)
	f.remove:SetShown(actions)
	if actions then f.remove:SetLabel(L[View.armed == "remove" and "TODO_CONFIRM" or "TODO_REMOVE"]) end
	local note, token = L[tasks and "TODO_NOTE" or "TODO_REM_NOTE"], "text-3"
	if View.armed == "remove" and row then note, token = L["TODO_ASK_REMOVE"], "warn" end
	f.note:SetText(note)
	Theme.Text(f.note, token)
	ns.Shell:SectionsChanged("todo")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("todo", { label = L["VIEW_TODO"], order = 78.4, dest = "personal", search = true, guildless = true,
		visible = function() return T() ~= nil and T().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.armed = nil end)
			View.refresh(f)
		end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.TodoView = View
	if ns.Bus then
		ns.Bus:On("TODO_CHANGED", function() View:Changed() end)
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
		ns.Bus:On("INVENTORY_CHANGED", function() View:Changed() end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("todo", function(page)
	if ns.TodoView then return ns.TodoView:Open(page) end
	return ns.Shell and ns.Shell:OpenView("todo")
end)
