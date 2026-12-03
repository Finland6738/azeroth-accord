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
--   View.ReasonText(e), .AddedText(e), .LastText(e, t), .TipLines(e)
--   View:Rows(), :SetSearch(text), :Select(id), :Open(id), :OpenForm({ name, guid, id }), :SetField(field, text),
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

View.search = ""
View.selected = nil       -- the id of the selected entry
View.armed = nil          -- "remove": the first click was made
View.form = nil           -- { id?, name, guid?, why, error? } while the form is open

local function B() return ns.Blacklist end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.ReasonText(e) return escape(e and e.why or "") end

function View.AddedText(e)
	if not (e and type(e.at) == "number" and e.at > 0) then return "-" end
	return date("%Y-%m-%d", e.at)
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
	local out = { escape(e.name) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(View.ReasonText(e), "text-1")
	add(L["BL_TIP_ADDED"]:format(View.AddedText(e)))
	if e.upd and e.at and e.upd > e.at then add(L["BL_TIP_CHANGED"]:format(date("%Y-%m-%d", e.upd))) end
	local by = e.by and ns.Characters and ns.Characters:Get(e.by)
	if by and by.name then add(L["BL_TIP_BY"]:format(escape(by.name))) end
	if View.LastNotice(e) then add(L["BL_TIP_LAST"]:format(View.LastText(e))) end
	if not e.guid and not e.demo then add(L["BL_TIP_NO_GUID"], "text-3") end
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

function View:Rows()
	if not (B() and (B().Enabled() or demo())) then return {} end
	local all = B():List()
	local needle = Fold(self.search or "")
	if needle == "" then return all end
	local out = {}
	for _, e in ipairs(all) do
		if Fold(e.name or ""):find(needle, 1, true) or Fold(e.why or ""):find(needle, 1, true) then out[#out + 1] = e end
	end
	return out
end

local function selectedRow()
	for _, r in ipairs(View.rows or {}) do if r.id == View.selected then return r end end
	return nil
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.armed = id, nil end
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
		self.form = { id = e.id, name = e.name, guid = e.guid, why = e.why }
	else
		local listed = spec.name and B():Match({ name = spec.name, guid = spec.guid })
		if listed then   -- already on the list: the page opens on it
			self.form = nil
			return self:Open(listed.id)
		end
		self.form = { name = spec.name or "", guid = spec.guid, why = "" }
	end
	self.armed = nil
	local shown = self:Open()
	local f = self.frame
	if f and f.why then
		if self.form.id or (self.form.name ~= "") then f.why:SetFocus() else f.name:SetFocus() end
	end
	return shown
end

function View:SetField(field, text)
	local form = self.form
	if not form or (field ~= "name" and field ~= "why") then return end
	text = type(text) == "string" and text or ""
	if field == "name" and text ~= form.name then form.guid = nil end   -- a name typed again is not the target's any more
	form[field] = text
	form.error = nil
	self:PaintCounter()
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
	self.form.name, self.form.guid, self.form.error = u.name, u.guid, nil
	self:Redraw()
	return true
end

function View:CancelForm()
	self.form = nil
	self:Redraw()
end

-- Save: a new entry, or the new reason of the entry edited. Returns true, or false plus the reason of Data/Blacklist.lua.
function View:Save()
	local form = self.form
	if not form then return false end
	local ok, why, old
	if form.id then
		ok, why = B():Edit(form.id, form.why)
	else
		ok, why, old = B():Add({ name = form.name, guid = form.guid, why = form.why })
		if ok then self.selected = ok.id end
	end
	if ok then
		self.form = nil
	else
		form.error = why
		if why == "exists" and old then self.selected = old.id end
	end
	self:Redraw()
	return ok and true or false, why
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
	self.armed = nil
	local ok, why = B():Remove(row.id)
	if ok then self.selected = nil end
	self:Redraw()
	return ok, why
end

-- The error line of the form, from a reason of Data/Blacklist.lua.
View.ERRORS = { name = "BL_ERR_NAME", why = "BL_ERR_WHY", long = "BL_ERR_LONG", full = "BL_ERR_FULL", exists = "BL_ERR_EXISTS",
	self = "BL_ERR_SELF", target = "BL_ERR_TARGET", readonly = "BL_ERR_READONLY", demo = "BL_ERR_DEMO", missing = "BL_ERR_MISSING" }

function View.ErrorText(why)
	local key = View.ERRORS[why]
	if not key then return nil end
	if why == "full" then return L[key]:format(B().MAX) end
	if why == "long" then return L[key]:format(B().WHY_MAX) end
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
		col("name", "BL_COL_PLAYER", { flex = 1, text = function(r) return escape(r.name) end,
			value = function(r) return lower(r.name or "") end, token = function() return "text-1" end }),
		col("why", "BL_COL_REASON", { flex = 1.8, text = View.ReasonText, value = function(r) return lower(r.why or "") end,
			token = function() return "text-2" end }),
		col("added", "BL_COL_ADDED", { width = 96, mono = true, text = View.AddedText, value = function(r) return r.at or 0 end,
			token = function() return "text-2" end }),
		col("last", "BL_COL_LAST", { width = 170, text = function(r) return View.LastText(r) end,
			value = function(r) return select(2, View.LastNotice(r)) or 0 end, token = function() return "text-2" end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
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
		onChange = function(text, user) if user then View:SetField("why", text) end end,
		onEnter = function() View:Save() end })
	f.why:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -8)
	f.why:SetPoint("RIGHT", form, "RIGHT", -72, 0)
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
	return form
end

function View.build(f)
	View.frame = f
	f.privacy = Widgets.Text(f, "Body", "text-2", "LEFT")
	f.privacy:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -12)
	f.privacy:SetWordWrap(false)
	f.privacy:SetText(L["BL_PRIVATE"])
	f.add = Widgets.Button(f, { icon = ns.Assets.ActionIcon("BL_NEW"), text = L["BL_NEW"], style = "tonal", dense = true,
		onClick = function() View:OpenForm({}) end })
	f.add:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	f.privacy:SetPoint("RIGHT", f.add, "LEFT", -12, 0)
	f.formFrame = buildForm(f)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.blacklist", sort = { id = "added", desc = true }, rowSetup = setupRow,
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
	f.note:SetWordWrap(false)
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
	f.formFrame:SetShown(form ~= nil)
	local top = View.TOP_HEIGHT + (form and View.FORM_HEIGHT or 0)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.emptyIcon:ClearAllPoints()
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -top - 48)
	if form then
		f.formTitle:SetText(form.id and L["BL_FORM_EDIT"]:format(escape(form.name)) or L["BL_FORM_NEW"])
		if f.name:GetText() ~= form.name then f.name:SetText(form.name) end
		if f.why:GetText() ~= form.why then f.why:SetText(form.why) end
		f.name:SetEnabled(form.id == nil)
		f.target:SetShown(form.id == nil)
		f.formError:SetText(View.ErrorText(form.error) or "")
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
		note, token = L["BL_ASK_REMOVE"]:format(escape(row.name)), "warn"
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
	LibStub("AceEvent-3.0"):Embed(Menu)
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
