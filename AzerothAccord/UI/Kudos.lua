-- KudosView: the "Kudos" page of the Community destination and the confirmation of a like with its note (M14.5; SPEC-18
-- §6.5; SPEC-10 Q61; ui-style §9). Lua 5.1.
-- The page: a sortable table of the notes that came with this account's likes (Date, Note, From: "Anonymous" unless the
-- sender signed it), kept only on this computer. Delete removes the selected one and Delete all every one (the second
-- click, Confirm). Nothing to answer: a note is not a chat.
-- The confirmation of a like (only with the switch "bulletin"; without it the like keeps the two clicks of SPEC-07): the
-- [Like] button of the Reputation page and of the member card opens a dialog with the optional note ("only <name> will
-- read it"), the switch "Sign it with my name" (off by default) and Like, the one filled button. A like cannot be taken
-- back, so the dialog says it.
--   View:OpenLike(guid), View:ConfirmLike()        the dialog
--   View:Select(e), View:PressDelete(), View:PressDeleteAll(), View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.KudosView, ns.modules = View, ns.modules or {}
ns.modules.KudosView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, date = ipairs, tostring, date

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 40
View.REFRESH_DELAY = 0.4
View.WIDTH, View.HEIGHT = 440, 300

View.selected = nil          -- the ledger entry id of the selected note
View.armed = nil             -- "delete" | "all": the first click was made
View.search = ""
View.liking = nil            -- the GUID the like dialog is open for

local function K() return ns.Kudos end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

local function nameOf(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or "?"
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.DateText(row) return ns.Dates.Day(row.at) end

function View.FromText(row)
	if row.s then return escape(row.s) end
	return L["KUDOS_ANONYMOUS"]
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function View:Rows()
	local out = {}
	local needle = self.search ~= "" and Fold(self.search) or nil
	for _, r in ipairs(K() and K().Enabled() and K():Received() or {}) do
		if not needle or Fold(r.r):find(needle, 1, true) or (r.s and Fold(r.s):find(needle, 1, true)) then out[#out + 1] = r end
	end
	return out
end

function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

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

function View:Select(e)
	if self.selected ~= e then self.selected, self.armed = e, nil end
	self:Redraw()
end

-- Delete: the first click asks, the second removes the selected note.
function View:PressDelete()
	if not self.selected then return false, "missing" end
	if self.armed ~= "delete" then
		self.armed = "delete"
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local ok = K():Delete(self.selected)
	self.selected = nil
	self:Redraw()
	return ok
end

-- Delete all: the first click asks, the second removes every note.
function View:PressDeleteAll()
	if self.armed ~= "all" then
		self.armed = "all"
		self:Redraw()
		return "armed"
	end
	self.armed, self.selected = nil, nil
	local ok = K():DeleteAll()
	self:Redraw()
	return ok
end

function View:Open()
	if not (K() and K().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("kudos") and true or false
	self:Redraw()
	return shown
end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("date", "KUDOS_COL_DATE", { width = 100, mono = true, text = View.DateText, value = function(r) return r.at end,
			token = function() return "text-2" end }),
		col("note", "KUDOS_COL_NOTE", { flex = 1, text = function(r) return escape(r.r) end, value = function(r) return r.r end,
			token = function() return "text-1" end }),
		col("from", "KUDOS_COL_FROM", { width = 150, text = View.FromText, value = function(r) return r.s or "" end,
			render = function(cell, r)
				cell:SetText(View.FromText(r))
				local e = r.s and ns.Roster and ns.Roster:ByName(r.s)
				if e then Widgets.PaintName(cell, e.classFile) else Theme.Text(cell, "text-3") end
			end }),
	}
end

function View.build(f)
	View.frame = f
	f.explain = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.explain:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -12)
	f.explain:SetPoint("RIGHT", f, "RIGHT", -240, 0)
	f.explain:SetWordWrap(true)
	f.explain:SetText(L["KUDOS_EXPLAIN"])
	f.deleteAll = Widgets.Button(f, { confirm = true, icon = ns.Assets.ActionIcon("KUDOS_DELETE_ALL"), text = L["KUDOS_DELETE_ALL"], style = "text", dense = true,
		onClick = function() View:PressDeleteAll() end })
	f.deleteAll:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.delete = Widgets.Button(f, { confirm = true, icon = ns.Assets.ActionIcon("KUDOS_DELETE"), text = L["KUDOS_DELETE"], style = "tonal", dense = true, onClick = function() View:PressDelete() end })
	f.delete:SetPoint("RIGHT", f.deleteAll, "LEFT", -8, 0)
	f.status = Widgets.Text(f, "Small", "warn", "LEFT")
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 4)
	f.status:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40, memory = "community.kudos",
		sort = { id = "date", desc = true }, emptyText = L["KUDOS_EMPTY"], emptyIcon = "heart",   -- the table centres the text under it
		isSelected = function(d) return d.e == View.selected end,
		onRowClick = function(d) View:Select(d.e) end, member = function(d) return d.s end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 24)
end

function View.refresh(f)
	local list = View:Rows()
	View.rows = list
	local selected
	for _, r in ipairs(list) do if r.e == View.selected then selected = r end end
	if not selected then View.selected = nil if View.armed == "delete" then View.armed = nil end end
	f.table:SetEmptyText(L[View.search ~= "" and "KUDOS_NO_MATCH" or "KUDOS_EMPTY"])
	f.table:SetData(list, true)
	f.delete:SetShown(selected ~= nil)
	f.delete:SetLabel(L[View.armed == "delete" and "KUDOS_CONFIRM" or "KUDOS_DELETE"])
	f.deleteAll:SetShown(#list > 0)
	f.deleteAll:SetLabel(L[View.armed == "all" and "KUDOS_CONFIRM" or "KUDOS_DELETE_ALL"])
	say(f.status, View.armed == "all" and L["KUDOS_ASK_ALL"] or (View.armed == "delete" and L["KUDOS_ASK_DELETE"]) or "", "warn")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("kudos", { label = L["VIEW_KUDOS"], order = 57, dest = "community", search = true,
		visible = function() return K() ~= nil and K().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.armed = nil end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The confirmation of a like, with its note
---------------------------------------------------------------------------------------------------------------------
local function buildLike()
	local w = View.WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordLikeDialog", { width = w, height = View.HEIGHT })
	local card = d.card
	d:SetTitle("")
	d.hint = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56)
	d.hint:SetWidth(w - 48)
	d.hint:SetWordWrap(true)
	d.label = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.label:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -104)
	d.label:SetWidth(w - 48)
	d.note = Widgets.EditBox(card, { width = w - 48, dense = true, maxBytes = K().MAX, placeholder = L["KUDOS_NOTE_HINT"] })
	d.note:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -122)
	d.sign = Widgets.Switch(card, {})
	d.sign:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -166)
	d.signLabel = Widgets.Text(card, "Body", "text-1", "LEFT")
	d.signLabel:SetPoint("LEFT", d.sign, "RIGHT", 12, 0)
	d.signLabel:SetText(L["KUDOS_SIGN"])
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -200)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("KUDOS_LIKE"), text = L["KUDOS_LIKE"], style = "filled", onClick = function() View:ConfirmLike() end })
	d.cancel = Widgets.Button(card, { text = L["KUDOS_CANCEL"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.note }, d.ok)
	return d
end

-- Opens the confirmation of a like to `guid`. Returns the dialog, or nil when the like cannot be given.
function View:OpenLike(guid)
	if not (K() and K().Enabled() and ns.Likes and ns.Likes:StateOf(guid) == "can") then return nil end
	if not self.likeDialog then self.likeDialog = buildLike() end
	local d = self.likeDialog
	self.liking = guid
	local name = escape(nameOf(guid))
	d.title:SetText(L["KUDOS_LIKE_TITLE"]:format(name))
	d.hint:SetText(L["KUDOS_LIKE_HINT"])
	d.label:SetText(L["KUDOS_NOTE_LABEL"]:format(name))
	d.note:SetText("")
	d.sign:SetOn(false, true)
	say(d.status, L["KUDOS_NOTE_PRIVACY"]:format(K().MAX))
	d:Open()
	return d
end

-- Like: gives the like with the note (if any). Returns what ReputationView:GiveLike returns.
function View:ConfirmLike()
	local d = self.likeDialog
	if not (d and self.liking) then return false, "off" end
	local note = d.note:GetText()
	if #K().Clean(note) > K().MAX then
		say(d.status, L["KUDOS_TOO_LONG"]:format(K().MAX), "err")
		return false, "note"
	end
	local guid = self.liking
	local result = ns.ReputationView and ns.ReputationView:GiveLike(guid, note, d.sign:IsOn())
	self.liking = nil
	d:Close()
	return result
end

if ns.addon then
	ns.addon.KudosView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("KUDOS_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.selected, View.armed, View.search, View.liking = nil, nil, "", nil
			if View.likeDialog then View.likeDialog:Close() end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("kudos", function() if ns.KudosView then ns.KudosView:Open() end end)
