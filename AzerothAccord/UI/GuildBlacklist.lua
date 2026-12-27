-- GuildBlacklistView: "Guild blacklist", a page of the Guild destination after "Guild addons" (M33.2; SPEC-31 §8, GBL-07 to GBL-13; ADR 0051;
-- SPEC-10 Q322, Q324; ui-style §9.9, §9.11). Lua 5.1. The page is there only while the switch `guildblacklist` is on (on since M33.4) and the
-- notes are on the new sync engine (Data/GuildBlacklist.lua).
--
-- The notes that members chose to share about players OUTSIDE the guild, one row for each player (GBL-10): the name, how many notes, the
-- newest one and its day. Every column sorts and the search finds names, notes and authors. A click on a row opens the player: every note,
-- the newest first, each with the character that wrote it and the day (GBL-07), and under them *Nobody checked these notes* (GBL-09). At the
-- left the table, at the right the open player; in a narrow panel (the guild window, or under 700 points) the open player takes the page, with
-- Back. A second mode, *What I share*, lists the own notes with the day they end and an icon to take each back (a second click confirms).
-- *Add* opens the form of the personal page (Blacklist), where a note is written and shared. Nothing here changes a note but the own ones, and
-- nothing is sent from a page: a click calls Data/GuildBlacklist.lua.
-- Officers (M33.3, SPEC-31 §5; asked of ns.Role here and again in Data/GuildBlacklist.lua): every note of another member has an icon, *Take
-- off*, that opens a small form at the foot of the open player for the reason, which is required (GBL-14); two more chips, *In the guild
-- now* (listed players who joined, an icon on their row, GBL-18) and *Taken off* (player, author, officer, reason, day, GBL-15). Members
-- see none of it.
--   View.Rows(), View.MineRows(), View.OffRows(), View.NoteLines(row), View.Foot(), View.CountText(n)
--   View:AskTakeOff(note), :SetReason(text), :ConfirmTakeOff(), :CancelTakeOff()
--   View:SetSearch(text), :SetMode("all" | "mine" | "joined" | "off"), :Select(key), :Back(), :Open(key), :EditNote(note), :TakeBack(id), :Add()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.GuildBlacklistView, ns.modules = View, ns.modules or {}
ns.modules.GuildBlacklistView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, lower, max, min = type, ipairs, tostring, string.lower, math.max, math.min

View.ICON = "block"
View.ROW_HEIGHT = 32
View.TOP_HEIGHT = 44
View.CHIPS_HEIGHT = 40
View.FOOT_HEIGHT = 40
View.NARROW_WIDTH = 700
View.DETAIL_WIDTH = 340
View.GAP = 12
View.PAD = 16
View.NOTE_HEIGHT = 96        -- one note in the open player: the author and the day, then up to three lines of text
View.HEAD_HEIGHT = 56        -- the name of the open player
View.WHEEL_STEP = 48
View.ACTION_WIDTH = 64       -- the column of the icon that takes a note back
View.FORM_HEIGHT = 176       -- the officer's form at the foot of the open player
View.JOINED_ICON = "groups"  -- a listed player who is in the guild now (docs/specs/ui-icons.md)

View.mode = "all"            -- "all": the guild's notes; "mine": What I share; officers: "joined" and "off"
View.taking = nil            -- the officer's form: { id, by, reason, error }
View.search = ""
View.selected = nil          -- the key of the open row: the GUID of the player, or "~<id of the first note>"
View.armed = nil             -- "take:<id of the note>": the first click of taking back was made
View.message = nil           -- { text, token }: what the last click did, in the foot line

local function GB() return ns.GuildBlacklist end
local function enabled() return GB() ~= nil and GB().Enabled() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end

---------------------------------------------------------------------------------------------------------------------
-- What is shown (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The character that wrote a note, as a name.
local function authorOf(note)
	if note.by and note.by ~= "" then return note.by end
	local name = ns.Provenance and ns.Provenance.AuthorName and ns.Provenance.AuthorName(note.char)
	return name or "?"
end

function View.Day(t) return type(t) == "number" and t > 0 and ns.Dates.Day(t) or "-" end

function View.CountText(n)
	if n == 1 then return L["GBL_ONE_NOTE"] end
	return L["GBL_NOTES"]:format(n)
end

local function keyOf(r) return r.guid or ("~" .. r.notes[1].rec.id) end

local function matches(r, needle)
	if needle == "" then return true end
	if Fold(r.notes[1].rec.n or ""):find(needle, 1, true) then return true end
	for _, n in ipairs(r.notes) do
		if Fold(n.rec.w or ""):find(needle, 1, true) or Fold(authorOf(n)):find(needle, 1, true) then return true end
	end
	return false
end

-- The rows of the table: { key, name, count, text (the newest note), at, row } for each player, as Data/GuildBlacklist.lua gives them.
function View.Rows()
	if not enabled() then return {} end
	local needle, out = Fold(View.search or ""), {}
	for _, r in ipairs(GB():People()) do
		if (View.mode ~= "joined" or r.joined) and matches(r, needle) then
			local newest = r.notes[1].rec
			out[#out + 1] = { key = keyOf(r), name = newest.n, count = #r.notes, text = newest.w, at = newest.time or 0, row = r, joined = r.joined }
		end
	end
	return out
end

-- The own notes, for *What I share*: { key = the id of the note, name, text, at, ends, rec }.
function View.MineRows()
	if not enabled() then return {} end
	local needle, out = Fold(View.search or ""), {}
	for _, rec in ipairs(GB():Own()) do
		if needle == "" or Fold(rec.n or ""):find(needle, 1, true) or Fold(rec.w or ""):find(needle, 1, true) then
			out[#out + 1] = { key = rec.id, name = rec.n, text = rec.w, at = rec.time or 0, ends = (rec.time or 0) + GB().LIFE, rec = rec }
		end
	end
	return out
end

-- What was taken off, for *Taken off* (officers only: the data gives nobody else anything): { key, name, author, officer, reason, at }.
function View.OffRows()
	if not enabled() then return {} end
	local needle, out = Fold(View.search or ""), {}
	for _, r in ipairs(GB():TakenOff()) do
		local row = { key = r.id, name = r.name, author = authorOf({ char = r.char }), officer = authorOf({ char = r.officer }), reason = r.reason, at = r.at }
		if needle == "" or Fold(row.name):find(needle, 1, true) or Fold(row.reason):find(needle, 1, true) or Fold(row.author):find(needle, 1, true)
			or Fold(row.officer):find(needle, 1, true) then out[#out + 1] = row end
	end
	return out
end

-- The notes of an open row, the newest first: { id, by (the character's name), own, at, text }.
function View.NoteLines(row)
	local out = {}
	for _, n in ipairs(row and row.notes or {}) do
		out[#out + 1] = { id = n.rec.id, char = n.char, by = authorOf(n), own = n.own == true, at = n.rec.time or 0, text = n.rec.w, rec = n.rec }
	end
	return out
end

local function totals()
	local players, notes, joined = 0, 0, 0
	for _, r in ipairs(GB():People()) do
		players, notes, joined = players + 1, notes + #r.notes, joined + (r.joined and 1 or 0)
	end
	return players, notes, joined
end

-- The foot line: how many players and notes, and that a note goes by itself (GBL-04, §6).
function View.Foot()
	if View.mode == "mine" then
		return L["GBL_FOOT_MINE"]:format(#GB():Own(), math.floor(GB().LIFE / 86400))
	end
	if View.mode ~= "all" then return L[View.mode == "off" and "GBL_FOOT_OFF" or "GBL_FOOT_JOINED"] end
	local players, notes = totals()
	return L["GBL_FOOT"]:format(players, notes, math.floor(GB().LIFE / 86400))
end

local function openRow()
	for _, r in ipairs(View.rows or {}) do if r.key == View.selected then return r end end
	return nil
end

-- The private list's entry that a note was written from, or nil (the entry was removed on another character).
local function entryOf(rec)
	local B = ns.Blacklist
	if not (B and rec) then return nil end
	local e, maybe = B:Match({ guid = rec.g, name = rec.n })
	if e and not maybe then return e end
	return nil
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

function View:SetMode(mode)
	if mode ~= "all" and mode ~= "mine" and not ((mode == "joined" or mode == "off") and officer()) then return end
	if mode == self.mode then return end
	self.mode, self.armed, self.message, self.taking = mode, nil, nil, nil
	self:Redraw()
end

-- Opens the player `key` (the page shows its notes); a second click on the open row is the same player again.
function View:Select(key)
	if self.selected ~= key then self.selected, self.armed, self.message, self.taking = key, nil, nil, nil end
	self:Redraw()
end

-- Back: a narrow page shows the table again.
function View:Back()
	self.selected, self.armed, self.message, self.taking = nil, nil, nil, nil
	self:Redraw()
end

-- Opens the page on the player `key` (a click on the box of Data/GuildBlacklistNotices.lua does this).
function View:Open(key)
	if not (enabled() and ns.Shell) then return false end
	self.mode, self.taking = "all", nil
	if key then self.selected, self.armed, self.message = key, nil, nil end
	local shown = ns.Shell:OpenView("gblacklist") and true or false
	self:Redraw()
	return shown
end

-- Add: the form of the personal page, where a note is written and shared (SPEC-31 §8).
function View:Add()
	if not (enabled() and ns.BlacklistView) then return false end
	return ns.BlacklistView:OpenForm({})
end

-- Change one of the own notes: the form of the private list with the entry it was written from. Without the entry (it was removed on
-- another character) a note can only be taken back.
function View:EditNote(note)
	local e = note and entryOf(note.rec)
	if not (e and ns.BlacklistView) then return false end
	return ns.BlacklistView:OpenForm({ id = e.id })
end

-- Take one of the own notes back: the first click asks, the second takes it back (GBL-04). The private entry stays.
function View:TakeBack(id)
	if not enabled() then return false, "off" end
	local key = "take:" .. tostring(id)
	if self.armed ~= key then
		local name = "?"
		for _, rec in ipairs(GB():Own()) do if rec.id == id then name = rec.n end end
		self.armed, self.message = key, { text = L["GBL_TAKE_BACK_ASK"]:format(escape(name)), token = "warn" }
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local ok, why = GB():StopNote(id)
	self.message = ok and { text = L["GBL_TAKEN_BACK"], token = "text-2" }
		or { text = ns.BlacklistView and ns.BlacklistView.ErrorText(why, "share") or L["BL_SHARE_OTHER"], token = "warn" }
	if ok and self.selected and not openRow() then self.selected = nil end
	self:Redraw()
	return ok and true or false, why
end

-- Officers: take off a note of another member (GBL-14). The icon opens the form, *Take off* with a reason does it.
function View:AskTakeOff(note)
	if not (enabled() and officer() and note and not note.own) then return false end
	if self.taking and self.taking.id == note.id then return self:CancelTakeOff() end   -- the icon again: the form goes
	self.taking, self.armed, self.message = { id = note.id, by = note.by, reason = "" }, nil, nil
	self:Redraw()
	local f = self.frame
	if f and f.detail and f.detail.form:IsShown() then
		f.detail.form.reason:SetText("")
		f.detail.form.reason:SetFocus()
	end
	return true
end

function View:SetReason(text)
	local t = self.taking
	if not t then return end
	t.reason = type(text) == "string" and text or ""
	if t.error then t.error = nil self:Redraw() end
	self:PaintReason()
end

function View:CancelTakeOff()
	self.taking = nil
	self:Redraw()
	return true
end

local OFF_ERRORS = { why = "GBL_OFF_WHY", long = "BL_ERR_LONG", none = "BL_ERR_MISSING" }

function View:ConfirmTakeOff()
	local t = self.taking
	if not (enabled() and t) then return false end
	local rec, why = GB():TakeOff(t.id, t.reason)
	if not rec then
		t.error = why
		self:Redraw()
		return false, why
	end
	self.taking, self.message = nil, { text = L["GBL_TAKEN_OFF"]:format(escape(t.by)), token = "text-2" }
	self:Redraw()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function say(t, text, token)
	t:SetText(text or "")
	Theme.Text(t, token or "text-3")
end

local function col(id, key, opts)
	opts.id, opts.title = id, key and L[key] or ""
	return opts
end

local function allColumns()
	return {
		col("name", "BL_COL_PLAYER", { flex = 1.2, text = function(r) return escape(r.name) end,
			render = function(cell, r)   -- officers: the icon of who is in the guild now; the row's tooltip says it
				Theme.Text(cell, "text-1")
				if not r.joined then return cell:SetText(escape(r.name)) end
				local red, green, blue = Theme.Color("warn")
				cell:SetText(escape(r.name) .. "  " .. ns.Assets.IconText(View.JOINED_ICON, 16, true, red, green, blue))
			end,
			value = function(r) return lower(r.name or "") end, token = function() return "text-1" end }),
		col("count", "GBL_COL_NOTES", { width = 76, mono = true, text = function(r) return tostring(r.count) end,
			value = function(r) return r.count end, token = function() return "text-2" end }),
		col("text", "GBL_COL_NEWEST", { flex = 2, text = function(r) return escape(r.text) end,
			value = function(r) return lower(r.text or "") end, token = function() return "text-2" end }),
		col("at", "GBL_COL_DAY", { width = 96, mono = true, text = function(r) return View.Day(r.at) end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
	}
end

local function mineColumns()
	return {
		col("name", "BL_COL_PLAYER", { flex = 1, text = function(r) return escape(r.name) end,
			value = function(r) return lower(r.name or "") end, token = function() return "text-1" end }),
		col("text", "GBL_COL_NOTE", { flex = 2, text = function(r) return escape(r.text) end,
			value = function(r) return lower(r.text or "") end, token = function() return "text-2" end }),
		col("at", "GBL_COL_DAY", { width = 96, mono = true, text = function(r) return View.Day(r.at) end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
		col("ends", "GBL_COL_ENDS", { width = 96, mono = true, text = function(r) return View.Day(r.ends) end,
			value = function(r) return r.ends end, token = function() return "text-2" end }),
		col("take", nil, { width = View.ACTION_WIDTH, sortable = false, render = function(cell) cell:SetText("") end }),
	}
end

local function offColumns()
	local function text(id, key, flex, token)
		return col(id, key, { flex = flex, text = function(r) return escape(r[id]) end, value = function(r) return lower(r[id] or "") end,
			token = function() return token or "text-2" end })
	end
	return {
		text("name", "BL_COL_PLAYER", 1.1, "text-1"),
		text("author", "GBL_COL_AUTHOR", 1),
		text("officer", "GBL_COL_OFFICER", 1),
		text("reason", "BL_COL_REASON", 1.8),
		col("at", "GBL_COL_OFF_DAY", { width = 96, mono = true, text = function(r) return View.Day(r.at) end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
	}
end

local function tipOf(d)
	local out = { escape(d.name), { text = escape(d.text or d.reason), token = "text-1" } }
	if d.joined then out[#out + 1] = { text = L["GBL_JOINED_TIP"], token = "warn" } end
	if d.officer then
		out[#out + 1] = { text = L["GBL_COL_AUTHOR"] .. ": " .. escape(d.author), token = "text-2" }
		out[#out + 1] = { text = L["GBL_COL_OFFICER"] .. ": " .. escape(d.officer), token = "text-2" }
	end
	return out
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, tipOf(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

-- The icon that takes an own note back, in the last column of *What I share*.
local function setupMineRow(row)
	setupRow(row)
	row.take = Widgets.IconButton(row, { icon = "cancel", size = 28,
		onClick = function(b) local d = b:GetParent().data if d then View:TakeBack(d.key) end end })
	row.take:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	Widgets.Tooltip.Attach(row.take, function() return { L["GBL_TAKE_BACK"] } end, "BOTTOM")
end

local function updateMineRow(row, d)
	local t = View.frame and View.frame.mine
	local p = t and t.pos and t.pos[5]
	row.take:ClearAllPoints()
	row.take:SetPoint("LEFT", row, "LEFT", p and (p.x + max(0, (p.w - 28) / 2)) or 8, 0)
	row.take:Show()
end

-- One note of the open player: who wrote it and the day, the text, and for an own note the icons to change it and to take it back.
local function newNote(parent)
	local n = CreateFrame("Frame", nil, parent)
	n:SetHeight(View.NOTE_HEIGHT)
	n.line = Widgets.Divider(n, "BORDER")
	n.line:SetPoint("BOTTOMLEFT", n, "BOTTOMLEFT", 0, 0)
	n.line:SetPoint("BOTTOMRIGHT", n, "BOTTOMRIGHT", 0, 0)
	n.by = Widgets.Text(n, "BodyMedium", "text-1", "LEFT")
	n.by:SetPoint("TOPLEFT", n, "TOPLEFT", 0, -10)
	n.by:SetWordWrap(false)
	n.you = Widgets.Badge(n, L["GBL_YOU"], "accent")
	n.at = Widgets.Text(n, "Small", "text-2", "RIGHT")
	n.at:SetWordWrap(false)
	n.take = Widgets.IconButton(n, { icon = "cancel", size = 28, onClick = function(b) local id = b:GetParent().id if id then View:TakeBack(id) end end })
	Widgets.Tooltip.Attach(n.take, function() return { L["GBL_TAKE_BACK"] } end, "BOTTOM")
	n.edit = Widgets.IconButton(n, { icon = "edit", size = 28, onClick = function(b) local note = b:GetParent().note if note then View:EditNote(note) end end })
	Widgets.Tooltip.Attach(n.edit, function() return { L["BL_EDIT"] } end, "BOTTOM")
	n.off = Widgets.IconButton(n, { icon = ns.Assets.ActionIcon("GBL_TAKE_OFF"), size = 28,
		onClick = function(b) local note = b:GetParent().note if note then View:AskTakeOff(note) end end })
	Widgets.Tooltip.Attach(n.off, function() return { L["GBL_TAKE_OFF"], { text = L["GBL_TAKE_OFF_TIP"], token = "text-2" } } end, "BOTTOM")
	n.text = Widgets.Text(n, "Body", "text-1", "LEFT")
	n.text:SetWordWrap(true)
	n.text:SetJustifyV("TOP")
	n.text:SetPoint("TOPLEFT", n, "TOPLEFT", 0, -38)
	n.text:SetPoint("RIGHT", n, "RIGHT", 0, 0)
	n.text:SetHeight(View.NOTE_HEIGHT - 46)
	return n
end

local function paintNote(n, note, width)
	n.id, n.note = note.id, note
	n:SetWidth(width)
	n.by:SetText(escape(note.by))
	n.by:ClearAllPoints()
	n.by:SetPoint("TOPLEFT", n, "TOPLEFT", 0, -10)
	n.you:SetShown(note.own)
	n.you:ClearAllPoints()
	n.you:SetPoint("LEFT", n.by, "RIGHT", 8, 0)
	n.by:SetWidth(max(40, width - 200))
	n.at:SetText(View.Day(note.at))
	n.at:ClearAllPoints()
	-- the icons of an own note at the right, the day before them
	local right = 0
	n.take:SetShown(note.own)
	n.edit:SetShown(note.own and entryOf(note.rec) ~= nil)
	n.take:ClearAllPoints()
	n.edit:ClearAllPoints()
	if note.own then
		n.take:SetPoint("TOPRIGHT", n, "TOPRIGHT", 0, -4)
		right = 32
		if n.edit:IsShown() then
			n.edit:SetPoint("TOPRIGHT", n, "TOPRIGHT", -32, -4)
			right = 64
		end
	end
	local off = not note.own and officer()
	n.off:SetShown(off)
	n.off:ClearAllPoints()
	if off then
		n.off:SetPoint("TOPRIGHT", n, "TOPRIGHT", 0, -4)
		right = 32
	end
	n.at:SetPoint("TOPRIGHT", n, "TOPRIGHT", -right - 4, -14)
	n.text:SetText(escape(note.text))
end

-- The officer's form at the foot of the open player: whose note, what happens, the reason and the two buttons.
local function buildTakeOff(d)
	local form = CreateFrame("Frame", nil, d)
	d.form = form
	form.parts = Theme.Panel(form, { radius = "medium", fill = "surface-1", border = false })
	form:SetPoint("LEFT", d, "LEFT", View.PAD - 4, 0)
	form:SetPoint("RIGHT", d, "RIGHT", -(View.PAD - 4), 0)
	form:SetHeight(View.FORM_HEIGHT)
	form.title = Widgets.Text(form, "BodyMedium", "text-1", "LEFT")
	form.title:SetPoint("TOPLEFT", form, "TOPLEFT", 12, -10)
	form.title:SetPoint("RIGHT", form, "RIGHT", -12, 0)
	form.title:SetWordWrap(false)
	form.help = Widgets.Text(form, "Small", "text-2", "LEFT")
	form.help:SetPoint("TOPLEFT", form, "TOPLEFT", 12, -30)
	form.help:SetPoint("RIGHT", form, "RIGHT", -12, 0)
	form.help:SetWordWrap(true)
	form.help:SetHeight(40)
	form.help:SetJustifyV("TOP")
	form.reason = Widgets.EditBox(form, { dense = true, maxBytes = GB().TEXT_MAX, placeholder = L["GBL_OFF_HINT"],
		onChange = function(text, user) if user then View:SetReason(text) end end })
	form.reason:SetPoint("TOPLEFT", form, "TOPLEFT", 12, -74)
	form.reason:SetPoint("RIGHT", form, "RIGHT", -68, 0)
	form.counter = Widgets.Text(form, "Small", "text-3", "LEFT")
	form.counter:SetPoint("LEFT", form.reason, "RIGHT", 8, 0)
	form.error = Widgets.Text(form, "Small", "err", "LEFT")
	form.error:SetPoint("TOPLEFT", form.reason, "BOTTOMLEFT", 0, -4)
	form.error:SetPoint("RIGHT", form, "RIGHT", -12, 0)
	form.error:SetWordWrap(false)
	form.ok = Widgets.Button(form, { icon = ns.Assets.ActionIcon("GBL_TAKE_OFF"), text = L["GBL_TAKE_OFF"], style = "filled", dense = true,
		onClick = function() View:ConfirmTakeOff() end })
	form.ok:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 12, 10)
	form.cancel = Widgets.Button(form, { text = L["BL_CANCEL"], style = "text", dense = true, onClick = function() View:CancelTakeOff() end })
	form.cancel:SetPoint("LEFT", form.ok, "RIGHT", 8, 0)
	Widgets.FormKeys({ form.reason }, form.ok)
	form:Hide()
end

-- The bytes of the reason: "37/120".
function View:PaintReason()
	local form = self.frame and self.frame.detail and self.frame.detail.form
	if not (form and self.taking) then return end
	form.counter:SetText(("%d/%d"):format(#GB().CleanText(self.taking.reason), GB().TEXT_MAX))
end

-- The notes of the open player in a frame that scrolls.
local function buildDetail(f)
	local d = Widgets.Card(f, {})
	f.detail = d
	d.back = Widgets.Button(d, { icon = ns.Assets.ActionIcon("CARD_BACK"), text = L["CARD_BACK"], style = "text", dense = true,
		onClick = function() View:Back() end })
	d.back:SetPoint("TOPLEFT", d, "TOPLEFT", 8, -8)
	d.title = Widgets.Text(d, "H2", "text-1", "LEFT")
	d.title:SetWordWrap(false)
	d.count = Widgets.Badge(d, "", "neutral")
	d.scroll = CreateFrame("ScrollFrame", nil, d)
	d.page = CreateFrame("Frame", nil, d.scroll)
	d.page:SetSize(200, 1)
	d.scroll:SetScrollChild(d.page)
	d.scroll:EnableMouseWheel(true)
	d.scroll.height = 0
	d.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	d.notes = {}
	d.nobody = Widgets.Text(d, "Small", "text-3", "LEFT")
	d.nobody:SetWordWrap(true)
	d.nobody:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", View.PAD, 12)
	d.nobody:SetPoint("RIGHT", d, "RIGHT", -View.PAD, 0)
	d.nobody:SetText(L["GBL_NOBODY"])
	buildTakeOff(d)
	d:Hide()
end

function View.build(f)
	View.frame = f
	-- two cards (the page has its own, Shell.OWN_CARD): the list at the left, the open player at the right
	f.main = Widgets.Card(f, {})
	local body = CreateFrame("Frame", nil, f.main)
	body:SetPoint("TOPLEFT", f.main, "TOPLEFT", View.PAD, -View.PAD)
	body:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -View.PAD, View.PAD)
	f.body = body
	f.intro = Widgets.Text(body, "Body", "text-2", "LEFT")
	f.intro:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -6)
	f.intro:SetWordWrap(true)
	f.intro:SetHeight(32)
	f.intro:SetJustifyV("TOP")
	f.intro:SetText(L["GBL_INTRO"])
	f.add = Widgets.Button(body, { icon = ns.Assets.ActionIcon("BL_NEW"), text = L["BL_NEW"], style = "tonal", dense = true,
		onClick = function() View:Add() end })
	f.add:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -4)
	f.intro:SetPoint("RIGHT", f.add, "LEFT", -12, 0)
	f.chips = Widgets.ChipRow(body, function(id) View:SetMode(id) end)
	f.chips:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -View.TOP_HEIGHT)
	f.chips:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -View.TOP_HEIGHT)
	local top = View.TOP_HEIGHT + View.CHIPS_HEIGHT
	f.table = Widgets.DataTable(body, allColumns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "guild.blacklist", sort = { id = "at", desc = true }, rowSetup = setupRow,
		isSelected = function(d) return d.key == View.selected end, onRowClick = function(d) View:Select(d.key) end })
	f.table:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -top)
	f.mine = Widgets.DataTable(body, mineColumns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "guild.blacklist.mine", sort = { id = "at", desc = true }, rowSetup = setupMineRow, rowUpdate = updateMineRow })
	f.mine:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -top)
	f.mine:Hide()
	f.off = Widgets.DataTable(body, offColumns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "guild.blacklist.off", sort = { id = "at", desc = true }, rowSetup = setupRow })
	f.off:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -top)
	f.off:Hide()
	buildDetail(f)
	f.foot = Widgets.Text(body, "Small", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, 0)
	f.foot:SetPoint("RIGHT", body, "RIGHT", -4, 0)
	f.foot:SetWordWrap(true)
	f.foot:SetHeight(28)
	f.foot:SetJustifyV("BOTTOM")
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords(View.ICON))
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f.empty:SetWordWrap(true)
	f:HookScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

-- A narrow page (the guild window, or under 700 points) shows the open player in place of the table.
function View.Narrow(width)
	local content = ns.Shell and ns.Shell.content
	return ((content and content.mode == "tab") or ((width or 0) > 0 and width < View.NARROW_WIDTH)) and true or false
end

local function paintDetail(f, row, width)
	local d = f.detail
	local lines = View.NoteLines(row.row)
	d:ClearAllPoints()
	d:Show()
	d.back:SetShown(f.narrow)
	local head = f.narrow and (View.HEAD_HEIGHT + 24) or View.HEAD_HEIGHT
	d.title:ClearAllPoints()
	d.title:SetPoint("TOPLEFT", d, "TOPLEFT", View.PAD, -(f.narrow and 44 or View.PAD))
	d.title:SetPoint("RIGHT", d, "RIGHT", -View.PAD - 90, 0)
	d.title:SetText(escape(row.name))
	d.count:ClearAllPoints()
	d.count:SetPoint("TOPRIGHT", d, "TOPRIGHT", -View.PAD, -(f.narrow and 46 or View.PAD + 2))
	d.count:SetBadge(View.CountText(#lines), "neutral")
	d.scroll:ClearAllPoints()
	d.scroll:SetPoint("TOPLEFT", d, "TOPLEFT", View.PAD, -head)
	local foot = officer() and 60 or 40   -- officers: the line about the other list too
	d.scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -View.PAD, foot + (View.taking and View.FORM_HEIGHT + 8 or 0))
	d.form:SetPoint("BOTTOM", d, "BOTTOM", 0, foot)
	d.form:SetShown(View.taking ~= nil)
	if View.taking then
		local why = View.taking.error
		d.form.title:SetText(L["GBL_TAKE_OFF_ASK"]:format(escape(View.taking.by)))
		d.form.help:SetText(L["GBL_TAKE_OFF_HELP"]:format(escape(View.taking.by)))
		d.form.error:SetText(not why and "" or why == "long" and L["BL_ERR_LONG"]:format(GB().TEXT_MAX) or L[OFF_ERRORS[why] or "BL_SHARE_OTHER"])
		View:PaintReason()
	end
	local inner = max(120, width - 2 * View.PAD)
	for i, line in ipairs(lines) do
		local n = d.notes[i]
		if not n then
			n = newNote(d.page)
			d.notes[i] = n
		end
		n:ClearAllPoints()
		n:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -(i - 1) * View.NOTE_HEIGHT)
		paintNote(n, line, inner)
		n:Show()
	end
	for i = #lines + 1, #d.notes do d.notes[i]:Hide() end
	d.scroll.height = #lines * View.NOTE_HEIGHT
	d.page:SetSize(inner, max(1, d.scroll.height))
	d.scroll:SetVerticalScroll(min(d.scroll:GetVerticalScroll() or 0, max(0, d.scroll.height - (d.scroll:GetHeight() or 0))))
end

function View.refresh(f)
	if not enabled() then return end
	local width = f:GetWidth() or 0
	local narrow = View.Narrow(width)
	f.narrow = narrow
	local isOfficer = officer()
	if not isOfficer then   -- not an officer any more: nothing of the officers' part stays on the page
		View.taking = nil
		if View.mode == "joined" or View.mode == "off" then View.mode = "all" end
	end
	local mine, off = View.mode == "mine", View.mode == "off"
	local list = mine and View.MineRows() or off and View.OffRows() or View.Rows()
	View.rows = list
	local row = not (mine or off) and openRow() or nil
	if not (mine or off) and not row then View.selected = nil end
	if View.taking then   -- the note of the form was taken back or taken off meanwhile
		local there = false
		for _, n in ipairs(row and row.row.notes or {}) do there = there or n.rec.id == View.taking.id end
		if not there then View.taking = nil end
	end
	local covered = narrow and row ~= nil   -- the open player takes the page, with Back
	-- the cards: the list, and the open player at its right (or over it)
	local detailWidth = (row and not narrow) and View.DETAIL_WIDTH or 0
	f.main:ClearAllPoints()
	f.main:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(detailWidth > 0 and (detailWidth + View.GAP) or 0), 0)
	f.main:SetShown(not covered)
	-- the chips: all, and what I share
	local items = { { id = "all", text = L["GBL_CHIP_ALL"] }, { id = "mine", text = L["GBL_CHIP_MINE"]:format(#GB():Own()), icon = "share" } }
	if isOfficer then
		items[3] = { id = "joined", text = L["GBL_CHIP_JOINED"]:format((select(3, totals()))), icon = View.JOINED_ICON, tip = { L["GBL_JOINED_TIP"] } }
		items[4] = { id = "off", text = L["GBL_CHIP_OFF"]:format(#GB():TakenOff()), icon = ns.Assets.ActionIcon("GBL_TAKE_OFF") }
	end
	f.chips:SetItems(items, View.mode)
	f.add:SetShown(not demo())
	local top = View.TOP_HEIGHT + View.CHIPS_HEIGHT
	local empty = #list == 0
	f.table:SetShown(not (mine or off) and not empty)
	f.mine:SetShown(mine and not empty)
	f.off:SetShown(off and not empty)
	local t = mine and f.mine or off and f.off or f.table
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -top)
	t:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	t:SetData(list, true)
	f.detail:Hide()
	if row then
		f.detail:ClearAllPoints()
		if narrow then
			f.detail:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			f.detail:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		else
			f.detail:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
			f.detail:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
			f.detail:SetWidth(detailWidth)
		end
		paintDetail(f, row, narrow and max(160, width) or detailWidth)
	end
	-- an empty page, and the page while the guild's notes are still coming
	f.emptyIcon:ClearAllPoints()
	f.emptyIcon:SetPoint("TOP", f.body, "TOP", 0, -top - 40)
	f.emptyIcon:SetShown(empty)
	f.empty:SetShown(empty)
	if empty then
		local key
		if View.search ~= "" then key = "BL_NO_MATCH"
		elseif mine then key = "GBL_EMPTY_MINE"
		elseif off then key = "GBL_EMPTY_OFF"
		elseif View.mode == "joined" then key = "GBL_EMPTY_JOINED"
		elseif ns.Shell.PageLoading and ns.Shell.PageLoading() then key = "GBL_LOADING"
		else key = "GBL_EMPTY" end
		f.empty:SetText(L[key])
	end
	-- the foot: the counts, or what the last click did (in the detail's own line when it covers the page)
	local text, token = View.Foot(), "text-3"
	if View.message then text, token = View.message.text, View.message.token end
	if empty and not View.message then text = "" end
	say(f.foot, text, token)
	say(f.detail.nobody, View.message and covered and View.message.text or L["GBL_NOBODY"] .. (isOfficer and " " .. L["GBL_NOT_BLOCKED"] or ""), View.message and covered and View.message.token or "text-3")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("gblacklist", { label = L["VIEW_GBL"], order = 71, dest = "guild", search = true,
		visible = enabled,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.armed, View.taking = nil, nil end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.GuildBlacklistView = View
	if ns.Bus then
		ns.Bus:On("GUILD_BLACKLIST_CHANGED", function() View:Changed() end)
		ns.Bus:On("BLACKLIST_CHANGED", function() View:Changed() end)
		ns.Bus:On("ROLE_CHANGED", function() View:Changed() end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("guildblacklist", function(page) if ns.GuildBlacklistView then return ns.GuildBlacklistView:Open(page) end end)
