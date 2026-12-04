-- GuildAddons: the "Guild addons" tab, which addons the guild's members use (SPEC-13 §8.6, M9.9; SPEC-10 Q11). Lua 5.1.
--
-- The sentence on top says out of how many members the counts are: those who run Accord and share their list. The table
-- has one row per addon: name (its title, else the folder; the folder is in the tooltip), members, share and versions in
-- use (the most used and "+N"), sorted by any column (members, most first, to begin with) and filtered by the panel's
-- search box. A row of an addon of one's own is marked. A click on a row shows under the table who uses it: officers and
-- the Guild Master everybody, anybody else only their own entry (Data/Census.lua decides: Census:Who). The frames only
-- draw: the data comes from Census:Summary and Census:Who and the plain functions below. The tab is there only while the
-- switch `census` is on.
-- Pinned addons (SPEC-13 §8.8, Data/AddonPins.lua): they stay on top under any sort, with a filled star; a pinned addon
-- nobody uses has a row of its own, and one this account lacks says so. Officers pin and unpin with the star, and under a
-- pinned addon they have two tabs, who has it and who lacks it, with Notify, Notify all online and Whisper.
--   View.Rows(search)        the rows of Census:Summary and of the pins that match, and the summary
--   View.Text(row, column)   the text of a cell ("name", "users", "share", "versions")
--   View.Sentence(total)     the denominator in words
--   View.TipLines(row)       the tooltip of a row
--   View.PinnedFirst(list)   the pinned rows before the others, each part keeping its order
--   View.StateText(m)        where a member who lacks a pinned addon is ("online", "offline, seen today"...)
--   View:Choose(folder)      shows (or, a second time, hides) who uses an addon
--   View:TogglePin(row), View:Ask(account), View:AskAll(), View:Whisper(m)   the officers' clicks
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.GuildAddonsView, ns.modules = View, ns.modules or {}
ns.modules.GuildAddonsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring
local floor, max, min = math.floor, math.max, math.min
local concat, sort = table.concat, table.sort

View.HEAD_HEIGHT = 26
View.DETAIL_HEIGHT = 224
View.DETAIL_TALL = 340       -- the most the card with the two tabs takes, on a tall page
View.PIN_WIDTH = 40          -- the column of the star
View.ACTION_WIDTH = 100      -- a button of a row of the missing members
View.TIP_VERSIONS = 8        -- versions a tooltip lists

View.selected = nil          -- the folder whose users are shown
View.search = ""
View.tab = "has"             -- the tab of a pinned addon: "has" | "missing"
View.message = nil           -- { text, token }: what the last click answered, until the next one

local function enabled() return ns.Census ~= nil and ns.Census.Enabled() end
local function lower(s) return type(s) == "string" and s:lower() or "" end

---------------------------------------------------------------------------------------------------------------------
-- What is shown (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The rows of the census, those of the pinned addons marked (`pinned`, `missing`: this account lacks it) and one added
-- for every pinned addon nobody shares.
local function allRows(summary)
	local pins = {}
	for _, p in ipairs(ns.AddonPins and ns.AddonPins:List() or {}) do pins[p.folder] = p end
	local out, listed = {}, {}
	for _, row in ipairs(summary.rows) do
		listed[row.folder] = true
		row.pinned = pins[row.folder] ~= nil
		row.missing = row.pinned and not (row.mine or row.here)
		out[#out + 1] = row
	end
	local here
	for folder, p in pairs(pins) do
		if not listed[folder] then
			if not here then
				here = {}
				for _, e in ipairs(ns.Census:Own() or {}) do here[e[1]] = true end
			end
			out[#out + 1] = { folder = folder, title = p.title, name = p.title or folder, users = 0, share = 0, versions = {},
				mine = false, here = here[folder] == true, pinned = true, missing = not here[folder] }
		end
	end
	sort(out, function(a, b)
		local c = ns.Normalize.Collate(a.name, b.name)
		if c ~= 0 then return c < 0 end
		return a.folder < b.folder
	end)
	return out
end

function View.Rows(search)
	local summary = ns.Census:Summary()
	local rows = allRows(summary)
	local query = Fold(search)
	if query == "" then return rows, summary, rows end
	local out = {}
	for _, row in ipairs(rows) do
		if Fold(row.name):find(query, 1, true) or Fold(row.folder):find(query, 1, true) then out[#out + 1] = row end
	end
	return out, summary, rows
end

function View.PinnedFirst(list)
	local rest, n = {}, 0
	for i = 1, #list do
		local row = list[i]
		if row.pinned then
			n = n + 1
			list[n] = row
		else
			rest[#rest + 1] = row
		end
	end
	for i, row in ipairs(rest) do list[n + i] = row end
	return list
end

function View.StateText(m)
	if m.online then return m.as and L["ADDONS_ONLINE_AS"]:format(m.as) or L["ADDONS_ONLINE"] end
	if not m.hours then return L["ADDONS_OFFLINE"] end
	if m.hours < 24 then return L["ADDONS_OFFLINE_HOURS"] end
	return L["ADDONS_OFFLINE_DAYS"]:format(floor(m.hours / 24))
end

local function versionText(version) return version or L["ADDONS_NO_VERSION"] end

function View.Text(row, column)
	if column == "name" then return row.name end
	if column == "users" then return tostring(row.users) end
	if column == "share" then return ("%d%%"):format(row.share) end
	if column == "versions" then
		local first = row.versions[1]
		if not first then return "" end
		local text = versionText(first.version)
		if #row.versions > 1 then text = ("%s (+%d)"):format(text, #row.versions - 1) end
		return text
	end
	return ""
end

function View.Sentence(total)
	if total <= 0 then return L["ADDONS_NOBODY"] end
	if total == 1 then return L["ADDONS_OUT_OF_ONE"] end
	return L["ADDONS_OUT_OF"]:format(total)
end

function View.TipLines(row)
	local lines = { row.name, { text = L["ADDONS_FOLDER"]:format(row.folder) } }
	if row.pinned then lines[#lines + 1] = L["ADDONS_PINNED"] end
	for i, v in ipairs(row.versions) do
		if i > View.TIP_VERSIONS then
			lines[#lines + 1] = L["ADDONS_OTHER_VERSIONS"]:format(#row.versions - View.TIP_VERSIONS)
			break
		end
		lines[#lines + 1] = L["ADDONS_VERSION_LINE"]:format(versionText(v.version), v.n)
	end
	if row.mine then lines[#lines + 1] = L["ADDONS_YOURS"]
	elseif row.here then lines[#lines + 1] = L["ADDONS_YOURS_NOT_SHARED"] end
	return lines
end

-- The rows of the table under the list: { name, chars, version } as texts.
function View.WhoRows(folder)
	local out = {}
	for _, w in ipairs(ns.Census:Who(folder)) do
		local name = w.name
		if w.own then name = (w.shared and L["ADDONS_YOU"] or L["ADDONS_YOU_NOT_SHARED"]):format(name) end
		out[#out + 1] = { name = name, member = w.name, chars = concat(w.chars, ", "), version = versionText(w.version),
			own = w.own }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The frames
---------------------------------------------------------------------------------------------------------------------
-- The name, with "You don't have it" after a pinned addon this account lacks.
local function nameText(row)
	if not row.missing then return row.name end
	local r, g, b = Theme.Color("warn")
	local mark = ns.Assets.IconText("warn", 14, true, r, g, b)
	return ("%s   %s |cff%02x%02x%02x%s|r"):format(row.name, mark, floor((r or 1) * 255), floor((g or 1) * 255),
		floor((b or 1) * 255), L["ADDONS_MISSING_MARK"])
end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		opts.text = opts.text or function(row) return View.Text(row, id) end
		return opts
	end
	return {
		-- the star is drawn by the row (rowSetup, rowUpdate): the cell stays empty
		col("pin", "ADDONS_COL_PIN", { width = View.PIN_WIDTH, sortable = false, text = function() return "" end }),
		col("name", "ADDONS_COL_NAME", { flex = 3, value = function(row) return lower(row.name) end, text = nameText,
			token = function(row) return (row.mine or row.here) and "accent-text" or "text-1" end }),
		col("users", "ADDONS_COL_USERS", { width = 96, mono = true, value = function(row) return row.users end }),
		col("share", "ADDONS_COL_SHARE", { width = 80, mono = true, value = function(row) return row.share end }),
		-- sorted by how many versions are in use, then by the most used one
		col("versions", "ADDONS_COL_VERSIONS", { flex = 2, value = function(row)
			return ("%04d %s"):format(#row.versions, lower(row.versions[1] and row.versions[1].version))
		end }),
	}
end

-- The star of a row: an officer's button (filled: pinned), everybody else's picture of a pinned addon.
local function setupRow(self, r)
	r.star = Widgets.IconButton(r, { icon = "star", size = 28, onClick = function() self:TogglePin(r.data) end })
	r.mark = Widgets.Icon(r, "star", 20, "accent", "ARTWORK")
	Widgets.Tooltip.Attach(r.star, function()
		local row = r.data
		if not row then return nil end
		if row.pinned then return { L["ADDONS_UNPIN"] } end
		local full = #ns.AddonPins:List() >= ns.AddonPins.MAX
		return { full and L["ADDONS_PIN_FULL"]:format(ns.AddonPins.MAX) or L["ADDONS_PIN"] }
	end, "RIGHT")
	Widgets.Tooltip.Attach(r, function(row) return row.data and View.TipLines(row.data) or nil end, "LEFT")
end

local function updateRow(r, row)
	local officer = ns.AddonPins ~= nil and ns.AddonPins.CanPin()
	r.star:SetShown(officer)
	r.mark:SetShown(not officer and row.pinned == true)
	if officer then
		ns.Assets.SetIcon(r.star.icon, "star", row.pinned == true)
		Theme.Tint(r.star.icon, row.pinned and "accent" or "text-3")
		r.star:ClearAllPoints()
		r.star:SetPoint("LEFT", r.cells.pin, "LEFT", -4, 0)
	else
		ns.Assets.SetIcon(r.mark, "star", true)
		r.mark:ClearAllPoints()
		r.mark:SetPoint("LEFT", r.cells.pin, "LEFT", 0, 0)
	end
end

local function whoColumns()
	local function col(id, key, flex)
		return { id = id, title = L[key], flex = flex, text = function(row) return row[id] end,
			token = function(row) return row.own and "accent-text" or "text-1" end }
	end
	return { col("name", "ADDONS_COL_WHO", 2), col("chars", "ADDONS_COL_CHARS", 3), col("version", "ADDONS_COL_VERSION", 1) }
end

local function missingColumns()
	return {
		{ id = "name", title = L["ADDONS_COL_WHO"], flex = 2, text = function(m) return m.name end,
			token = function(m) return (m.own and "accent-text") or (m.online and "text-1") or "text-3" end },
		{ id = "state", title = L["ADDONS_COL_STATE"], flex = 3, text = View.StateText,
			token = function(m) return m.online and "text-2" or "text-3" end },
		-- Notify (or when it went out) and Whisper, drawn by the row
		{ id = "actions", title = "", width = 2 * View.ACTION_WIDTH + 8, sortable = false, text = function() return "" end },
	}
end

local function setupMissing(self, r)
	local function button(key, onClick)   -- a button of a narrow row keeps its text only
		return Widgets.Button(r, { text = L[key], style = "outlined", height = Widgets.HEIGHT.small, width = View.ACTION_WIDTH,
			onClick = onClick })
	end
	r.ask = button("ADDONS_NOTIFY", function() if r.data then self:Ask(r.data.account) end end)
	r.whisper = button("ADDONS_WHISPER_BUTTON", function() if r.data then self:Whisper(r.data) end end)
	r.asked = Widgets.Text(r, "Small", "text-2", "RIGHT")
	r.asked:SetWidth(View.ACTION_WIDTH)
	Widgets.Tooltip.Attach(r.ask, function() return { L["ADDONS_NOTIFY_TIP"] } end, "LEFT")
	Widgets.Tooltip.Attach(r.whisper, function() return { L["ADDONS_WHISPER_TIP"] } end, "LEFT")
end

local function updateMissing(r, m)
	local cell = r.cells.actions
	r.ask:SetShown(not m.asked and not m.own)
	r.ask:SetEnabled(m.online)
	r.asked:SetShown(m.asked ~= nil)
	if m.asked then
		r.asked:SetText(L["ADDONS_NOTIFIED"]:format(ns.Provenance.AgeText(max(0, ns.Compat.ServerTime() - m.asked))))
	end
	r.whisper:SetShown(not m.own)
	r.whisper:SetEnabled(m.online)
	r.ask:ClearAllPoints()
	r.ask:SetPoint("LEFT", cell, "LEFT", 0, 0)
	r.asked:ClearAllPoints()
	r.asked:SetPoint("LEFT", cell, "LEFT", 0, 0)
	r.whisper:ClearAllPoints()
	r.whisper:SetPoint("LEFT", cell, "LEFT", View.ACTION_WIDTH + 8, 0)
end

local function place(f)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.HEAD_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, f.detail:IsShown() and f.detail:GetHeight() + 8 or 0)
end

local function buildDetail(self, f)
	local d = Widgets.Card(f)
	d:SetHeight(View.DETAIL_HEIGHT)
	d:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	d:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	d.title = Widgets.Text(d, "BodyMedium", "text-1", "LEFT")
	d.title:SetPoint("TOPLEFT", d, "TOPLEFT", 14, -10)
	d.title:SetPoint("RIGHT", d, "RIGHT", -110, 0)
	if d.title.SetWordWrap then d.title:SetWordWrap(false) end
	d.close = Widgets.Button(d, { text = L["ADDONS_CLOSE"], style = "text", height = Widgets.HEIGHT.small, width = 90,
		onClick = function() View:Choose(nil) end })
	d.close:SetPoint("TOPRIGHT", d, "TOPRIGHT", -8, -6)
	d.note = Widgets.Text(d, "Small", "text-3", "LEFT")
	if d.note.SetWordWrap then d.note:SetWordWrap(false) end
	d.tabs = Widgets.ChipRow(d, function(id)
		self.tab, self.message = id, nil
		self:Redraw()
	end)
	d.tabs:SetPoint("TOPLEFT", d, "TOPLEFT", 14, -40)
	d.tabs:SetPoint("RIGHT", d, "RIGHT", -230, 0)
	d.all = Widgets.Button(d, { text = L["ADDONS_NOTIFY_ALL"]:format(0), style = "tonal", icon = "bell",
		height = Widgets.HEIGHT.small, onClick = function() self:AskAll() end })
	d.all:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -40)
	d.table = Widgets.DataTable(d, whoColumns(), { pool = 8, emptyIcon = "extension", emptyText = "", memory = "addons.who",
		member = function(row) return row.member end })
	d.missing = Widgets.DataTable(d, missingColumns(), { pool = 8, rowHeight = 36, emptyIcon = "extension", emptyText = L["ADDONS_NOBODY_MISSING"],
		rowSetup = function(r) setupMissing(self, r) end, rowUpdate = updateMissing,
		member = function(m) return m.char or m.name end })
	d:Hide()
	return d
end

-- The card's parts for an addon with the two tabs (`tabbed`) or without.
local function shapeDetail(f, tabbed)
	local d = f.detail
	local height = View.DETAIL_HEIGHT
	if tabbed then height = max(height + 40, min(View.DETAIL_TALL, floor((f:GetHeight() or 0) * 0.55))) end
	d:SetHeight(height)
	d.tabs:SetShown(tabbed)
	d.note:ClearAllPoints()
	local top, bottom = 52, 8
	if tabbed then
		-- the tabs under the title, the note at the bottom
		d.note:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 8)
		top, bottom = 80, 28
	else
		d.note:SetPoint("TOPLEFT", d, "TOPLEFT", 14, -32)
	end
	d.note:SetPoint("RIGHT", d, "RIGHT", tabbed and -14 or -110, 0)
	for _, t in ipairs({ d.table, d.missing }) do
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", d, "TOPLEFT", 8, -top)
		t:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -8, bottom)
	end
end

local function refreshDetail(self, f, byFolder)
	local d = f.detail
	local row = View.selected and byFolder[View.selected]
	if not row then
		View.selected = nil
		d:Hide()
		return
	end
	d:Show()
	local officer = ns.Census.CanSeeNames()
	local tabbed = row.pinned == true and ns.AddonPins.CanPin()
	shapeDetail(f, tabbed)
	local rows = View.WhoRows(row.folder)
	local missing = tabbed and ns.AddonPins:Missing(row.folder) or {}
	local onMissing = tabbed and self.tab == "missing"
	d.title:SetText(tabbed and row.name or (officer and L["ADDONS_WHO"] or L["ADDONS_WHO_OWN"]):format(row.name))
	local askable = 0
	for _, m in ipairs(missing) do
		if m.online and not m.own and not m.asked then askable = askable + 1 end
	end
	if tabbed then
		d.tabs:SetItems({ { id = "has", text = L["ADDONS_TAB_HAS"]:format(row.users) },
			{ id = "missing", text = L["ADDONS_TAB_MISSING"]:format(#missing) } }, onMissing and "missing" or "has")
	end
	d.all:SetShown(onMissing)
	d.all:SetLabel(L["ADDONS_NOTIFY_ALL"]:format(askable))
	d.all:SetEnabled(askable > 0)
	local message = onMissing and self.message
	if message then
		Widgets.Say(d.note, message.text, message.token)
	else
		local note
		if onMissing then note = L["ADDONS_MISSING_NOTE"]
		elseif officer then note = L["ADDONS_WHO_NOTE"]
		elseif #rows == 0 then note = L["ADDONS_WHO_NOT_YOURS"]
		else note = L["ADDONS_WHO_ONLY_OFFICERS"] end
		Widgets.Say(d.note, note, "text-3")
	end
	d.table:SetShown(not onMissing)
	d.missing:SetShown(onMissing)
	if onMissing then d.missing:SetData(missing, true) else d.table:SetData(rows, true) end
end

function View:Redraw()
	local f = self.frame
	if not (f and enabled()) then return end
	local rows, summary, all = View.Rows(View.search)
	local byFolder, pinned = {}, 0
	for _, row in ipairs(all) do
		byFolder[row.folder] = row
		if row.pinned then pinned = pinned + 1 end
	end
	local sentence = View.Sentence(summary.total)
	if pinned > 0 then sentence = ns.Locales.Sentences(sentence, L["ADDONS_PINNED_N"]:format(pinned)) end
	local failed = self.message and self.message.head
	Widgets.Say(f.sentence, failed and self.message.text or sentence, failed and self.message.token or "text-2")
	refreshDetail(self, f, byFolder)
	place(f)
	self.shown = rows
	f.table:SetEmptyText(View.search ~= "" and L["ADDONS_NO_MATCH"] or L["ADDONS_EMPTY"])
	f.table:SetData(rows, true)
end

function View:Choose(folder)
	if folder == self.selected then folder = nil end
	self.selected, self.tab, self.message = folder, "has", nil
	if self.frame then
		self.frame.detail.table:SetOffset(0)
		self.frame.detail.missing:SetOffset(0)
		self:Redraw()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The officers' clicks
---------------------------------------------------------------------------------------------------------------------
function View:TogglePin(row)
	if not row then return false end
	local ok, why = ns.AddonPins:Set(row.folder, not row.pinned, row.title)
	self.message = nil
	if not ok then
		local text = why == "full" and L["ADDONS_PIN_FULL"]:format(ns.AddonPins.MAX) or L["ADDONS_PIN_FAILED"]
		self.message = { text = text, token = "warn", head = true }
	end
	self:Redraw()
	return ok
end

local function answered(self, ok, text)
	self.message = { text = text, token = ok and "ok" or "err" }
	self:Redraw()
	return ok
end

function View:Ask(account)
	if not self.selected then return false end
	local ok = ns.AddonPins:Ask(self.selected, account)
	return answered(self, ok, ok and L["ADDONS_NOTIFY_SENT"]:format(1) or L["ADDONS_NOTIFY_FAILED"])
end

function View:AskAll()
	if not self.selected then return false end
	local n = ns.AddonPins:AskAll(self.selected)
	return answered(self, n > 0, n > 0 and L["ADDONS_NOTIFY_SENT"]:format(n) or L["ADDONS_NOTIFY_FAILED"])
end

-- Runs in the click: the chat box opens with the text typed in.
function View:Whisper(m)
	if not (self.selected and m and m.char) then return false end
	if ns.AddonPins:Whisper(m.char, self.selected) then return true end
	return answered(self, false, L["ADDONS_WHISPER_FAILED"])
end

-- While the view is on screen the roster is watched: the counts are of the members it lists.
local function watch(f, on)
	if on and not f.watching then
		f.watching = true
		if ns.Roster then ns.Roster:Watch() end
	elseif not on and f.watching then
		f.watching = false
		if ns.Roster then ns.Roster:Unwatch() end
	end
end

function View:Build(f)
	self.frame = f
	f.sentence = Widgets.Text(f, "Body", "text-2", "LEFT")
	f.sentence:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
	f.sentence:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.detail = buildDetail(self, f)
	f.table = Widgets.DataTable(f, columns(), { emptyIcon = "extension", emptyText = L["ADDONS_EMPTY"], memory = "addons.list",
		sort = { id = "users", desc = true }, prepare = View.PinnedFirst,
		onRowClick = function(row) View:Choose(row.folder) end,
		-- the add-on whose users are shown below; the player's own ones have their name in accent-text
		isSelected = function(row) return row.folder == View.selected end,
		rowSetup = function(row) setupRow(self, row) end, rowUpdate = updateRow })
	place(f)
	f:SetScript("OnShow", function() watch(f, true) View:Redraw() end)
	f:SetScript("OnHide", function() watch(f, false) end)
	watch(f, true)
	self:Redraw()
end

function View:Search(text)
	self.search = text or ""
	if self.frame then
		self.frame.table:SetOffset(0)
		self:Redraw()
	end
end

function View:Changed()
	if enabled() and self.frame and self.frame:IsVisible() then self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("addons", { label = L["VIEW_ADDONS"], order = 70, search = true, visible = enabled,
		onSearch = function(text) View:Search(text) end, build = function(f) View:Build(f) end })
end

if ns.addon then
	ns.addon.GuildAddonsView = View
	if ns.Bus then
		ns.Bus:On("CENSUS_CHANGED", function() View:Changed() end)
		ns.Bus:On("PINS_CHANGED", function() View:Changed() end)
		ns.Bus:On("ROLE_CHANGED", function() View:Changed() end)
		ns.Bus:On("SETTINGS_CHANGED", function() View:Changed() end)
		ns.Bus:On("GUILD_CHANGED", function() View.selected, View.message = nil, nil View:Changed() end)
	end
end
