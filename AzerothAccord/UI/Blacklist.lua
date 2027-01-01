-- BlacklistView: "Blacklist", the last page of the Personal destination (M19.10; SPEC-23 §2.7; SPEC-10 Q170, Q185, Q192;
-- ui-style §9.9, §9.11). Lua 5.1.
-- The player's private blacklist (Data/Blacklist.lua): a line says that only they see it, then the table:
--   Player       the name (the name column of the rule of 2026-12-01), "maybe"-free: what the player wrote or the game gave
--   Reason       cut to the column, whole in the tooltip
--   Added        the date
--   Last notice  the last notice and its kind, with its age
-- Every column sorts; the search filters by name and reason. Add opens a form above the table: the name (Use target fills
-- it with the current target), the reason (required, at most 120 bytes, with a counter), Save and Cancel. A click selects
-- a row: Edit (the reason only, never empty) and Remove (the icon of a person, a second click confirms). Opened from the
-- right-click menu of a player, the member card or /accord blacklist <name>, the form comes with the name filled in.
-- Nothing here is sent (SPEC-23 PER-01, §7). The demo shows two invented entries and changes nothing (PER-08).
-- With the switch `guildblacklist` on (M33.2, SPEC-31 §2, §8; it is on since M33.4) the form has two buttons in place of Save, *Share with the
-- guild* and *Only for me*, with the line of GBL-08 before the click; the table has the column *Shared*, an icon with a tooltip in each row
-- (`share`: shared until a day, a second click stops it; `lock`: only for the player, a click opens the form to read the text again and share
-- it, GBL-03; *differs*: the guild reads another text); and the line *It is never sent* goes. Off, nothing of this is there.
--   View.ShareState(e) -> "shared" | "differs" | "private" | nil (off), the note; :PressShared(id); :Save(mode) with "share" or "private"
--   View.ReasonText(e), .AddedText(e), .LastText(e, t), .TipLines(e)
--   View:Rows(), :SetSearch(text), :Select(id), :Open(id), :OpenForm({ name, guid, id }), :SetField(field, text),
--   :PickReason(key): a ready reason in the field
--   :UseTarget(), :Save(), :CancelForm(), :PressEdit(), :PressRemove()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.BlacklistView, ns.modules = View, ns.modules or {}
ns.modules.BlacklistView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, lower, max = type, ipairs, tostring, string.lower, math.max

View.ROW_HEIGHT = 32
View.TOP_HEIGHT = 44
View.FORM_HEIGHT = 148
View.FOOT_HEIGHT = 40
View.NAME_WIDTH = 240
View.ICON = "block"
View.SHARE_HEIGHT = 56         -- the form is this much taller with the line before the click and a line for what is refused
View.SHARED_WIDTH = 84
View.PICK_WIDTH = 260
View.PICK_ROW = 40             -- the row of the ready reasons, when they have no room beside *Use target*
-- The ready reasons, for who has no time to write (owner, 2026-12-21): facts, no judgement of the player. In a group first, then trade and chat.
-- A pick only writes the text in the field, in the player's language; the entry and the shared note hold a plain text as before.
View.READY = { "BL_READY_LEFT", "BL_READY_SILENT", "BL_READY_LOOT", "BL_READY_NEED", "BL_READY_RULES", "BL_READY_AWAY", "BL_READY_WIPE", "BL_READY_INSULT",
	"BL_READY_KICK", "BL_READY_NOREASON", "BL_READY_ROLE", "BL_READY_PULL", "BL_READY_GOLD", "BL_READY_PAY", "BL_READY_BEG", "BL_READY_RUN", "BL_READY_CHAT",
	"BL_READY_POSE" }
View.ICONS = { shared = "share", private = "lock" }   -- the column Shared (docs/specs/ui-icons.md)

View.search = ""
View.selected = nil       -- the id of the selected entry
View.armed = nil          -- "remove": the first click was made
View.form = nil           -- { id?, name, guid?, why, error?, from? } while the form is open (from: "share", the reason is a share's)
View.message = nil        -- { text, token }: what the last click did, in the foot line, until the next one

local function B() return ns.Blacklist end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
-- The shared blacklist (Data/GuildBlacklist.lua) when it is on and the page is not the demo, else nil.
local function GB()
	local g = ns.GuildBlacklist
	if g and g.Enabled() and not demo() then return g end
	return nil
end
View.GB = GB

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.ReasonText(e) return escape(e and e.why or "") end

function View.AddedText(e)
	if not (e and type(e.at) == "number" and e.at > 0) then return "-" end
	return ns.Dates.Day(e.at)
end

-- The last notice of an entry: its kind and its age ("Whispered · 2 hours ago"), "-" for none.
function View.LastNotice(e)
	local kind, at
	for k, t in pairs(type(e) == "table" and type(e.seen) == "table" and e.seen or {}) do
		if type(t) == "number" and (not at or t > at) then kind, at = k, t end
	end
	return kind, at
end

function View.LastText(e, t)
	local kind, at = View.LastNotice(e)
	if not kind then return "-" end
	return L["BL_KIND_" .. kind:upper()] .. " · " .. ns.Provenance.AgeText(max(0, (t or now()) - at))
end

function View.TipLines(e)
	local out = { escape(B().NameOf(e)) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(View.ReasonText(e), "text-1")
	add(L["BL_TIP_ADDED"]:format(View.AddedText(e)))
	if e.upd and e.at and e.upd > e.at then add(L["BL_TIP_CHANGED"]:format(ns.Dates.Day(e.upd))) end
	local by = e.by and ns.Characters and ns.Characters:Get(e.by)
	if by and by.name then add(L["BL_TIP_BY"]:format(escape(by.name))) end
	if View.LastNotice(e) then add(L["BL_TIP_LAST"]:format(View.LastText(e))) end
	if not e.guid and not e.demo then add(L["BL_TIP_NO_GUID"], "text-3") end
	local state, rec = View.ShareState(e)
	if state then add(View.ShareText(state, rec), state == "differs" and "warn" or "text-2") end
	return out
end

-- Is the entry in the guild's list? "shared": the guild reads this text; "differs": it reads another one (the entry was changed on a
-- character of another guild); "private": nobody but the player. nil when the shared blacklist is off or in the demo. Second value: the note.
function View.ShareState(e)
	local gb = GB()
	if not (gb and type(e) == "table" and not e.demo and type(e.name) == "string") then return nil end
	local rec, differs = gb:Note(e)
	if not rec then return "private" end
	return differs and "differs" or "shared", rec
end

function View.ShareText(state, rec)
	if state == "shared" and rec then
		return L["BL_SHARED_TIP"]:format(ns.Dates.Day((rec.time or 0) + ns.GuildBlacklist.LIFE))
	end
	return L[state == "differs" and "BL_DIFFERS_TIP" or "BL_PRIVATE_TIP"]
end

local RANK = { shared = 2, differs = 1, private = 0 }
function View.ShareRank(e) return RANK[View.ShareState(e) or "private"] end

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

function View:Rows()
	if not (B() and (B().Enabled() or demo())) then return {} end
	local all = B():List()
	local needle = Fold(self.search or "")
	if needle == "" then return all end
	local out = {}
	for _, e in ipairs(all) do
		if Fold(B().NameOf(e) or ""):find(needle, 1, true) or Fold(e.why or ""):find(needle, 1, true) then out[#out + 1] = e end
	end
	return out
end

local function selectedRow()
	for _, r in ipairs(View.rows or {}) do if r.id == View.selected then return r end end
	return nil
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.armed, self.message = id, nil, nil end
	self:Redraw()
end

-- Opens the page, with the entry `id` selected when given (a notice opens it so).
function View:Open(id)
	if not (B() and B().Enabled() and ns.Shell) then return false end
	if id then self.selected, self.armed = id, nil end
	local shown = ns.Shell:OpenView("blacklist") and true or false
	self:Redraw()
	return shown
end

-- Opens the page with the form: a new entry with `spec.name` (and its GUID) filled in, or the entry `spec.id` to edit.
function View:OpenForm(spec)
	spec = type(spec) == "table" and spec or {}
	if not (B() and B().Enabled()) then return false end
	if spec.id then
		local e = B():Get(spec.id)
		if not e then return false end
		self.form = { id = e.id, name = B().NameOf(e), guid = e.guid, why = e.why }
	else
		local listed = spec.name and B():Match({ name = spec.name, guid = spec.guid })
		if listed then   -- already on the list: the page opens on it
			self.form = nil
			return self:Open(listed.id)
		end
		self.form = { name = ns.Compat.ShownName(spec.name) or "", guid = spec.guid, why = "" }
	end
	self.armed, self.message = nil, nil
	local shown = self:Open()
	local f = self.frame
	if f and f.why then
		if self.form.id or (self.form.name ~= "") then f.why:SetFocus() else f.name:SetFocus() end
	end
	return shown
end

-- The key of the ready reason that `text` is, or nil.
local function readyKey(text)
	for _, key in ipairs(View.READY) do if L[key] == text then return key end end
	return nil
end

-- The menu says the ready reason that is in the field, and its own name for any other text.
local function syncPick()
	local pick, form = View.frame and View.frame.pick, View.form
	if not (pick and form) then return end
	local key = readyKey(B().CleanWhy(form.why))
	if key == pick:Selected() then return end
	if key then return pick:Select(key, true) end
	pick.value = nil
	pick:SetChoices(pick.choices)
end

function View:SetField(field, text)
	local form = self.form
	if not form or (field ~= "name" and field ~= "why") then return end
	text = type(text) == "string" and text or ""
	if field == "name" and text ~= form.name then form.guid = nil end   -- a name typed again is not the target's any more
	form[field] = text
	form.error = nil
	syncPick()
	self:PaintCounter()
end

-- A ready reason goes in the field: in place of nothing or of another ready one, after a text that the player wrote. Saves nothing.
function View:PickReason(key)
	local form, text = self.form, L[key]
	if not form or not text then return false end
	local old = B().CleanWhy(form.why)
	if old ~= "" and old ~= text and not readyKey(old) then
		text = old .. (old:find("%p$") and " " or ". ") .. text
	end
	self:SetField("why", text)
	self:Redraw()
	local f = self.frame
	if f and f.why then
		f.why:SetText(text)
		f.why:SetFocus()
	end
	return true
end

-- Use target: the name and the GUID of the player targeted.
function View:UseTarget()
	if not self.form or self.form.id then return false end
	local u = ns.Compat.Unit.Player("target")
	if not u then
		self.form.error = "target"
		self:Redraw()
		return false
	end
	self.form.name, self.form.guid, self.form.error = ns.Compat.ShownName(u.name), u.guid, nil
	self:Redraw()
	return true
end

function View:CancelForm()
	self.form = nil
	self.message = nil
	self:Redraw()
end

-- Save: a new entry, or the new reason of the entry edited. Returns true, or false plus the reason of Data/Blacklist.lua.
-- With the shared blacklist on there are two ways (SPEC-31 §2): mode "share" saves the entry and then shares it, "private" saves it and
-- takes back a note the guild had (Stop comes BEFORE Edit, or Edit would write the new text in the guild). An entry that was saved and not
-- shared stays on the list, private, and the foot line says why (a first name alone, a guildmate, ten notes already...). The first value is
-- true then too, the second the reason of the share.
function View:Save(mode)
	local form = self.form
	if not form then return false end
	local gb = GB()
	if not gb then mode = nil elseif mode ~= "share" then mode = "private" end
	local ok, why, old, id
	form.from = nil
	if form.id then
		local entry = B():Get(form.id)
		if mode == "private" and entry and gb:Note(entry) then
			local stopped, no = gb:Stop(form.id)
			if not stopped then
				form.error, form.from = no or "other", "share"
				self:Redraw()
				return false, no
			end
		end
		ok, why = B():Edit(form.id, form.why)
		id = form.id
	else
		ok, why, old = B():Add({ name = form.name, guid = form.guid, why = form.why })
		if ok then self.selected, id = ok.id, ok.id end
	end
	if not ok then
		form.error = why
		if why == "exists" and old then self.selected = old.id end
		self:Redraw()
		return false, why
	end
	self.form, self.message = nil, nil
	if mode == "share" then
		local rec, no = gb:Share(id)
		if not rec then
			self.message = { text = L["BL_SAVED_PRIVATE"]:format(View.ErrorText(no, "share") or L["BL_SHARE_OTHER"]), token = "warn" }
			self:Redraw()
			return true, no
		end
	end
	self:Redraw()
	return true
end

-- The icon of the column Shared. A note that is shared is stopped by a second click (GBL-04); an entry that nobody shares, or whose
-- note says another text, opens the form with its text, to be read again before the click that shares it (GBL-03).
function View:PressShared(id)
	local gb = GB()
	local e = gb and B():Get(id)
	if not e then return false, "missing" end
	local state = View.ShareState(e)
	self.selected = id
	if state ~= "shared" then return self:OpenForm({ id = id }) end
	local key = "stop:" .. id
	if self.armed ~= key then
		self.armed, self.message = key, { text = L["BL_ASK_STOP"]:format(escape(B().NameOf(e))), token = "warn" }
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local n, why = gb:Stop(id)
	self.message = n and { text = L["BL_STOPPED"]:format(escape(B().NameOf(e))), token = "text-2" }
		or { text = View.ErrorText(why, "share") or L["BL_SHARE_OTHER"], token = "warn" }
	self:Redraw()
	return n and true or false, why
end

function View:PressEdit()
	local row = selectedRow()
	if not row or row.demo then return false end
	return self:OpenForm({ id = row.id })
end

-- Remove: the first click asks, the second removes the entry.
function View:PressRemove()
	local row = selectedRow()
	if not row or row.demo then return false, "missing" end
	if self.armed ~= "remove" then
		self.armed = "remove"
		self:Redraw()
		return "armed"
	end
	self.armed, self.message = nil, nil
	local ok, why = B():Remove(row.id)
	if ok then self.selected = nil
	else self.message = { text = View.ErrorText(why, "share") or View.ErrorText(why) or L["BL_SHARE_OTHER"], token = "warn" } end
	self:Redraw()
	return ok, why
end

-- The error line of the form, from a reason of Data/Blacklist.lua.
View.ERRORS = { name = "BL_ERR_NAME", why = "BL_ERR_WHY", long = "BL_ERR_LONG", full = "BL_ERR_FULL", exists = "BL_ERR_EXISTS",
	self = "BL_ERR_SELF", target = "BL_ERR_TARGET", readonly = "BL_ERR_READONLY", demo = "BL_ERR_DEMO", missing = "BL_ERR_MISSING" }
-- What the guild refuses (Data/GuildBlacklist.lua: Share, Changed; M33.2). `full` and `name` are another thing there: the guild's list is full,
-- and Share wants a whole name (Q335).
View.SHARE_ERRORS = { name = "BL_SHARE_NAME", guildmate = "BL_SHARE_GUILDMATE", mine = "BL_SHARE_MINE", full = "BL_SHARE_FULL",
	rate = "BL_SHARE_RATE", roster = "BL_SHARE_ROSTER", why = "BL_ERR_WHY", long = "BL_ERR_LONG", demo = "BL_ERR_DEMO",
	missing = "BL_ERR_MISSING" }

-- `from` "share": the reason came from the guild's side (Share, Stop); otherwise from the private list, whose Edit can also give the
-- reasons of the guild's rules (a shared entry is written in the guild first).
function View.ErrorText(why, from)
	local key
	if from == "share" then key = View.SHARE_ERRORS[why]
	else key = View.ERRORS[why] or View.SHARE_ERRORS[why] end
	if not key and type(why) == "string" and (from == "share" or GB()) then key = "BL_SHARE_OTHER" end
	if not key then return nil end
	if key == "BL_ERR_FULL" then return L[key]:format(B().MAX) end
	if key == "BL_ERR_LONG" then return L[key]:format(B().WHY_MAX) end
	if key == "BL_SHARE_MINE" then return L[key]:format(ns.GuildBlacklist.MINE) end
	return L[key]
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function say(t, text, token)
	t:SetText(text or "")
	Theme.Text(t, token or "text-3")
end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("name", "BL_COL_PLAYER", { flex = 1, text = function(r) return escape(B().NameOf(r)) end,
			value = function(r) return lower(B().NameOf(r) or "") end, token = function() return "text-1" end }),
		col("why", "BL_COL_REASON", { flex = 1.8, text = View.ReasonText, value = function(r) return lower(r.why or "") end,
			token = function() return "text-2" end }),
		col("added", "BL_COL_ADDED", { width = 96, mono = true, text = View.AddedText, value = function(r) return r.at or 0 end,
			token = function() return "text-2" end }),
		col("last", "BL_COL_LAST", { width = 170, text = function(r) return View.LastText(r) end,
			value = function(r) return select(2, View.LastNotice(r)) or 0 end, token = function() return "text-2" end }),
		-- the icon of the column is a button of the row (setupRow, updateRow); the cell itself is empty
		GB() and col("shared", "BL_COL_SHARED", { width = View.SHARED_WIDTH, value = View.ShareRank, render = function(cell) cell:SetText("") end }) or nil,
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
	row.share = Widgets.IconButton(row, { icon = View.ICONS.private, size = 28,
		onClick = function(b) local d = b:GetParent().data if d then View:PressShared(d.id) end end })
	row.share:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	Widgets.Tooltip.Attach(row.share, function(b)
		local d = b:GetParent().data
		local state, rec = View.ShareState(d)
		return state and { View.ShareText(state, rec) } or nil
	end, "BOTTOM")
	row.share:Hide()
end

-- The icon of the column Shared: `share` for a note the guild reads, `lock` for an entry only the player reads.
local function updateRow(row, d)
	local state = View.ShareState(d)
	local t = View.frame and View.frame.table
	local p = t and t.pos and t.pos[#t.columns or 0]
	if not (state and p and t.columns and t.columns[#t.columns].id == "shared") then
		row.share:Hide()
		return
	end
	row.share:ClearAllPoints()
	row.share:SetPoint("LEFT", row, "LEFT", p.x + max(0, (p.w - 28) / 2), 0)
	row.share:SetIcon(state == "private" and View.ICONS.private or View.ICONS.shared)
	row.share:Show()
end

-- The counter of the reason: "37/120", in the error colour beyond.
function View:PaintCounter()
	local f = self.frame
	if not (f and f.counter and self.form) then return end
	local n = #(B().CleanWhy(self.form.why))
	f.counter:SetText(("%d/%d"):format(n, B().WHY_MAX))
	Theme.Text(f.counter, n > B().WHY_MAX and "err" or "text-3")
end

local function buildForm(f)
	local form = CreateFrame("Frame", nil, f)
	form:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOP_HEIGHT)
	form:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	form:SetHeight(View.FORM_HEIGHT - 8)
	f.formFrame = form
	form.parts = Theme.Panel(form, { radius = "medium", fill = "surface-1", border = false })
	f.formTitle = Widgets.Text(form, "BodyMedium", "text-1", "LEFT")
	f.formTitle:SetPoint("TOPLEFT", form, "TOPLEFT", 16, -12)
	f.name = Widgets.EditBox(form, { width = View.NAME_WIDTH, dense = true, maxLetters = 48, placeholder = L["BL_NAME_HINT"],
		onChange = function(text, user) if user then View:SetField("name", text) end end })
	f.name:SetPoint("TOPLEFT", f.formTitle, "BOTTOMLEFT", 0, -8)
	f.target = Widgets.Button(form, { text = L["BL_USE_TARGET"], style = "outlined", dense = true,
		onClick = function() View:UseTarget() end })
	f.target:SetPoint("LEFT", f.name, "RIGHT", 8, 0)
	f.why = Widgets.EditBox(form, { dense = true, placeholder = L["BL_WHY_HINT"],
		onChange = function(text, user) if user then View:SetField("why", text) end end })
	f.why:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -8)
	f.why:SetPoint("RIGHT", form, "RIGHT", -72, 0)
	-- the ready reasons: a drop-down of the kit, five rows and a scroll bar; placed by placePick
	local ready = {}
	for i, key in ipairs(View.READY) do ready[i] = { id = key, text = L[key] } end
	f.pick = Widgets.Select(form, { width = View.PICK_WIDTH, choices = ready, placeholder = L["BL_PICK"], onSelect = function(key) View:PickReason(key) end })
	f.counter = Widgets.Text(form, "Small", "text-3", "LEFT")
	f.counter:SetPoint("LEFT", f.why, "RIGHT", 8, 0)
	f.save = Widgets.Button(form, { icon = ns.Assets.ActionIcon("BL_SAVE"), text = L["BL_SAVE"], style = "filled", dense = true,
		onClick = function() View:Save() end })
	f.save:SetPoint("TOPLEFT", f.why, "BOTTOMLEFT", 0, -8)
	f.cancel = Widgets.Button(form, { text = L["BL_CANCEL"], style = "text", dense = true, onClick = function() View:CancelForm() end })
	f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
	f.formError = Widgets.Text(form, "Small", "err", "LEFT")
	f.formError:SetPoint("LEFT", f.cancel, "RIGHT", 12, 0)
	f.formError:SetPoint("RIGHT", form, "RIGHT", -16, 0)
	f.formError:SetWordWrap(false)
	-- the shared blacklist (M33.2): the line before the click, and two buttons in place of Save (placed by layoutForm)
	f.warn = Widgets.Text(form, "Small", "text-2", "LEFT")
	f.warn:SetWordWrap(true)
	f.warn:SetHeight(32)
	f.warn:SetJustifyV("TOP")
	f.warn:SetText(L["BL_SHARE_WARN"])
	f.share = Widgets.Button(form, { icon = ns.Assets.ActionIcon("BL_SHARE"), text = L["BL_SHARE"], style = "filled", dense = true,
		onClick = function() View:Save("share") end })
	f.only = Widgets.Button(form, { icon = ns.Assets.ActionIcon("BL_ONLY_ME"), text = L["BL_ONLY_ME"], style = "tonal", dense = true,
		onClick = function() View:Save("private") end })
	Widgets.FormKeys({ f.name, f.why }, f.save)
	return form
end

-- The three buttons of the form are wider than a narrow panel (a long word in some language): Cancel goes to the top right corner.
local function fitCancel(f)
	local room = f.formFrame:GetWidth() or 0
	local need = (f.share:GetWidth() or 0) + (f.only:GetWidth() or 0) + (f.cancel:GetWidth() or 0) + 16 + 32
	local tight = room > 0 and need > room
	if tight == f.cancelTight then return end
	f.cancelTight = tight
	f.cancel:ClearAllPoints()
	if tight then f.cancel:SetPoint("TOPRIGHT", f.formFrame, "TOPRIGHT", -8, -6)
	else f.cancel:SetPoint("LEFT", f.only, "RIGHT", 8, 0) end
end

-- The ready reasons beside *Use target*, or on a row of their own in a narrow panel. Returns the height that the row adds.
local function placePick(f)
	local room = f:GetWidth() or 0
	local own = room > 0 and room < 16 + View.NAME_WIDTH + 8 + (f.target:GetWidth() or 0) + 8 + View.PICK_WIDTH + 16
	if own ~= f.pickOwn then
		f.pickOwn = own
		f.pick:ClearAllPoints()
		f.why:ClearAllPoints()
		if own then f.pick:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -8)
		else f.pick:SetPoint("LEFT", f.target, "RIGHT", 8, 0) end
		f.why:SetPoint("TOPLEFT", own and f.pick or f.name, "BOTTOMLEFT", 0, -8)
		f.why:SetPoint("RIGHT", f.formFrame, "RIGHT", -72, 0)
	end
	return own and View.PICK_ROW or 0
end

-- The form with Save (the private list alone) or with the line and the two buttons (the shared blacklist on). Placed again only when that
-- changes.
local function layoutForm(f, gb)
	if f.gbForm == gb then return end
	f.gbForm = gb
	f.save:SetShown(not gb)
	f.warn:SetShown(gb)
	f.share:SetShown(gb)
	f.only:SetShown(gb)
	f.cancel:ClearAllPoints()
	f.formError:ClearAllPoints()
	if gb then
		f.warn:ClearAllPoints()
		f.warn:SetPoint("TOPLEFT", f.why, "BOTTOMLEFT", 0, -8)
		f.warn:SetPoint("RIGHT", f.formFrame, "RIGHT", -16, 0)
		f.formError:SetPoint("TOPLEFT", f.warn, "BOTTOMLEFT", 0, -2)
		f.formError:SetPoint("RIGHT", f.formFrame, "RIGHT", -16, 0)
		f.share:ClearAllPoints()
		f.share:SetPoint("TOPLEFT", f.formError, "BOTTOMLEFT", 0, -4)
		f.only:ClearAllPoints()
		f.only:SetPoint("LEFT", f.share, "RIGHT", 8, 0)
		f.cancel:SetPoint("LEFT", f.only, "RIGHT", 8, 0)
		f.cancelTight = false
	else
		f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
		f.formError:SetPoint("LEFT", f.cancel, "RIGHT", 12, 0)
		f.formError:SetPoint("RIGHT", f.formFrame, "RIGHT", -16, 0)
	end
	f.formError:SetWordWrap(gb)
	f.formError:SetHeight(gb and 16 or 0)
	f.cancelTight = false
	Widgets.FormKeys({ f.name, f.why }, gb and f.only or f.save)   -- Enter never shares: only the click on Share with the guild does (GBL-03)
end

function View.build(f)
	View.frame = f
	f.privacy = Widgets.Text(f, "Body", "text-2", "LEFT")
	f.privacy:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -12)
	f.privacy:SetWordWrap(false)
	f.privacy:SetText(L[GB() and "BL_PRIVATE_SHARED" or "BL_PRIVATE"])
	f.add = Widgets.Button(f, { icon = ns.Assets.ActionIcon("BL_NEW"), text = L["BL_NEW"], style = "tonal", dense = true,
		onClick = function() View:OpenForm({}) end })
	f.add:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	f.privacy:SetPoint("RIGHT", f.add, "LEFT", -12, 0)
	f.formFrame = buildForm(f)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.blacklist", sort = { id = "added", desc = true }, rowSetup = setupRow, rowUpdate = updateRow,
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end, member = function(d) return d.guid end })
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.remove = Widgets.Button(f, { icon = ns.Assets.ActionIcon("BL_REMOVE"), text = L["BL_REMOVE"], style = "text", dense = true,
		onClick = function() View:PressRemove() end })
	f.remove:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 4)
	f.edit = Widgets.Button(f, { icon = ns.Assets.ActionIcon("BL_EDIT"), text = L["BL_EDIT"], style = "tonal", dense = true,
		onClick = function() View:PressEdit() end })
	f.edit:SetPoint("RIGHT", f.remove, "LEFT", -8, 0)
	f.note = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 12)
	f.note:SetPoint("RIGHT", f.edit, "LEFT", -12, 0)
	f.note:SetWordWrap(true)   -- a refusal of the guild takes two lines in a narrow panel
	f.note:SetHeight(28)
	f.note:SetJustifyV("BOTTOM")
	f.gbColumns = GB() ~= nil
	f:HookScript("OnSizeChanged", function() if f:IsVisible() and View.form then View:Redraw() end end)   -- the buttons of the form fit the width
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords(View.ICON))
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", f, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", f, "RIGHT", -24, 0)
end

function View.refresh(f)
	local list = View:Rows()
	View.rows = list
	local row = selectedRow()
	if not row then View.selected, View.armed = nil, nil end
	local isDemo = demo()
	-- the form
	local form = View.form
	if isDemo then form, View.form = nil, nil end
	local gb = GB() ~= nil
	layoutForm(f, gb)
	f.privacy:SetText(L[gb and "BL_PRIVATE_SHARED" or "BL_PRIVATE"])
	if f.gbColumns ~= gb then   -- the column Shared comes and goes with the switch
		f.gbColumns = gb
		f.table:SetColumns(columns())
	end
	f.formFrame:SetShown(form ~= nil)
	local tall = View.FORM_HEIGHT + (gb and View.SHARE_HEIGHT or 0) + placePick(f)
	syncPick()
	f.formFrame:SetHeight(tall - 8)
	local top = View.TOP_HEIGHT + (form and tall or 0)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.emptyIcon:ClearAllPoints()
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -top - 48)
	if form then
		if gb then fitCancel(f) end
		f.formTitle:SetText(form.id and L["BL_FORM_EDIT"]:format(escape(form.name)) or L["BL_FORM_NEW"])
		if f.name:GetText() ~= form.name then f.name:SetText(form.name) end
		if f.why:GetText() ~= form.why then f.why:SetText(form.why) end
		f.name:SetEnabled(form.id == nil)
		f.target:SetShown(form.id == nil)
		local text, token = View.ErrorText(form.error, form.from), "err"
		local entry = gb and form.id and B():Get(form.id)
		local rec, differs = nil, nil
		if entry then rec, differs = ns.GuildBlacklist:Note(entry) end
		if not text and rec and differs then text, token = L["BL_FORM_DIFFERS"]:format(escape(rec.w)), "warn" end
		Theme.Text(f.formError, token)
		f.formError:SetText(text or "")
		View:PaintCounter()
	end
	f.add:SetShown(not isDemo and form == nil)
	-- the table
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "BL_NO_MATCH" or "BL_EMPTY"]) end
	f.table:SetData(list, true)
	local actions = row ~= nil and not row.demo
	f.edit:SetShown(actions)
	f.remove:SetShown(actions)
	if actions then f.remove:SetLabel(L[View.armed == "remove" and "BL_CONFIRM" or "BL_REMOVE"]) end
	local note, token = L["BL_NOTE"], "text-3"
	if View.armed == "remove" and row then
		note, token = L["BL_ASK_REMOVE"]:format(escape(B().NameOf(row))), "warn"
	elseif View.message then
		note, token = View.message.text, View.message.token
	elseif not empty then
		note = L["BL_FOOT"]:format(#list)
	end
	say(f.note, note, token)
	View.drawn = (View.drawn or 0) + 1
end

---------------------------------------------------------------------------------------------------------------------
-- The right-click menu of a player, the member card, the request of the group finder
---------------------------------------------------------------------------------------------------------------------
-- The entry "Add to blacklist" (or "On your blacklist" for a listed player) in the game's menus of a player, with
-- Menu.ModifyMenu like the Discover guild entry of M20.4 (UI/DiscoveryMenu.lua; SPEC-25 §8, R47 [verify on Forever]).
-- The entry only opens Accord's page: no protected call, nothing in the game's menus changes.
local Menu = { state = { hooked = 0, tried = 0, shown = 0, clicked = 0 } }
View.Menu = Menu

-- The person of a menu: { name, guid? } of a unit that is another player or a name of the chat; nil otherwise.
function Menu.Who(ctx)
	local DM = ns.DiscoveryMenu
	local spec = DM and DM.Spec(ctx)
	if not spec then return nil end
	if spec.unit then
		local u = ns.Compat.Unit.Player(spec.unit)
		return u and { name = u.name, guid = u.guid } or nil
	end
	local name = spec.name
	if spec.server and spec.server ~= "" and not name:find("-", 1, true) then name = name .. "-" .. spec.server end
	if ns.Transport and ns.Transport.IsSelf and ns.Transport.IsSelf(name) then return nil end
	return { name = name }
end

function Menu.OnMenu(owner, root, ctx)
	if not (B() and B().Enabled()) or demo() or type(root) ~= "table" then return end
	local who = Menu.Who(ctx)
	if not who then return end
	local listed = B():Match(who)
	Menu.state.shown = Menu.state.shown + 1
	if type(root.CreateDivider) == "function" then pcall(root.CreateDivider, root) end
	if type(root.CreateButton) == "function" then
		pcall(root.CreateButton, root, L[listed and "BL_MENU_LISTED" or "BL_ADD"], function()
			Menu.state.clicked = Menu.state.clicked + 1
			if listed then View:Open(listed.id) else View:OpenForm(who) end
		end)
	end
end

function Menu.Hook()
	local st = Menu.state
	if st.hooked > 0 then return true end
	st.tried = st.tried + 1
	local DM = ns.DiscoveryMenu
	if not (DM and ns.Compat.Menu.Available()) then return false end
	local n = 0
	for _, tag in ipairs(DM.TAGS) do
		if ns.Compat.Menu.Modify(tag, Menu.OnMenu) then n = n + 1 end
	end
	st.hooked = n
	return n > 0
end

function Menu.Status()
	local st = Menu.state
	if st.hooked > 0 then return ("menu hooked %d, shown %d, clicked %d"):format(st.hooked, st.shown, st.clicked) end
	return ("menu not available after %d tries (fallback: /accord blacklist)"):format(st.tried)
end

-- The member card: "Add to blacklist" in the row of commands, or the mark "On your blacklist" with the reason (Q185).
function View.CardSection(e)
	if not (B() and B().Enabled()) or demo() or type(e) ~= "table" or type(e.guid) ~= "string" then return nil end
	if e.isSelf or e.guid == ns.Compat.Player.GUID() then return nil end
	if ns.Partners and ns.Partners.Own()[e.guid] then return nil end
	local name = e.name
	local listed, maybe = B():Match({ guid = e.guid, name = name })
	if listed then
		return { id = "blacklist", title = L["BL_CARD_TITLE"], lines = {
			{ text = L[maybe and "BL_CARD_MAYBE" or "BL_CARD_LISTED"], tip = { L["BL_CARD_LISTED"], View.ReasonText(listed) },
				icon = View.ICON, onClick = function() View:Open(listed.id) end },
			{ text = View.ReasonText(listed), muted = true },
		} }
	end
	return { id = "blacklist", title = L["BL_CARD_TITLE"], lines = {
		{ text = L["BL_ADD"], label = L["BL_ADD"], top = "blacklist", icon = View.ICON,
			onClick = function() View:OpenForm({ name = name, guid = e.guid }) end },
	} }
end

-- The mark of a request of the group finder: { why, maybe } for a listed player, else nil.
function View.RequestMark(name, guid)
	if not (B() and B().Enabled()) or demo() then return nil end
	local listed, maybe = B():Match({ name = name, guid = guid })
	if not listed then return nil end
	return { why = View.ReasonText(listed), maybe = maybe }
end

if ns.Shell then
	ns.Shell:RegisterView("blacklist", { label = L["VIEW_BL"], order = 78.5, dest = "personal", search = true, guildless = true,
		visible = function() return B() ~= nil and B().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.armed = nil end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.MemberCard then
	ns.MemberCard.AddSection("blacklist", 9, View.CardSection)
	ns.MemberCard.SECTION_ICONS.blacklist = View.ICON
end

if ns.addon then
	ns.addon.BlacklistView = View
	ns.EmbedEvents(Menu)
	if ns.Bus then
		ns.Bus:On("BLACKLIST_CHANGED", function()
			View:Changed()
			if ns.MemberCard then ns.MemberCard:Refresh() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (B() and B().Enabled()) then return end
			if not Menu.Hook() then
				Menu:RegisterEvent("ADDON_LOADED", function(_, name)
					if ns.DiscoveryMenu and name == ns.DiscoveryMenu.BLIZZARD_MENU and Menu.Hook() then Menu:UnregisterEvent("ADDON_LOADED") end
				end)
			end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
-- an entry of the private blacklist, or its page
ns.Pages.Register("blacklist", function(id)
	if ns.BlacklistView then return ns.BlacklistView:Open(id) end
	return ns.Shell and ns.Shell:OpenView("blacklist")
end)
-- /accord blacklist [name | guild]
ns.Pages.Register("blacklist.command", function(rest)
	local V = ns.BlacklistView
	if not V then return false end
	-- /accord blacklist guild: the guild's page (SPEC-31 §8; only while the shared blacklist is on)
	local GV, GB = ns.GuildBlacklistView, ns.GuildBlacklist
	if rest and rest:lower() == "guild" and GV and GB and GB.Enabled() then return GV:Open() end
	return V:OpenForm({ name = rest ~= "" and rest or nil })
end)
