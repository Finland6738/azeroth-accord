-- SettingsModel: the options of Azeroth Accord, the sizes of the saved data and "Clear guild data" (M6.1, SPEC-04 §4).
-- Pure Lua, no frame: UI/Settings.lua draws it in the Settings view of the panel and in the game's Settings window.
-- Lua 5.1. The option table is the one definition: key, saved path, default, who sees it and the texts. Defaults come
-- from Config.defaults, so a damaged value falls back to the same default the wiki lists.
--
-- Options saved per ACCOUNT (AzerothAccordDB.settings), so every character of the player behaves the same:
--   notifyOfficer   a chat line when a bank request arrives that an officer has not seen (officers only)
--   notifyDecision  a chat line when a bank request of the player was approved, rejected or fulfilled
--   floatIcon       the floating notification icon on screen (officers: applications; without a guild: Guild Finder)
--   floatPending    the officers' icon only while an application waits for an answer
--   syncPause       pause the guild sync inside instances (Net/Sync.lua, SPEC-02 §4.8): off by default (owner 2026-12-04)
-- Nothing the addon shares has an option: it is always on (owner, 2026-11-30, ADR 0031). The pause in instances only
-- delays it: what waited goes out after the instance.
-- The look (theme, effects, animations, font: account.settings.*, M6.14) has its own small table, Model.LOOK, read by the
-- Appearance card; UI/Theme.lua applies a change at once.
-- Elsewhere, and only listed here for the page: the Discord name (account.settings.discord, Data/Contacts.lua), the main
-- character (Data/Accounts.lua) and the Roster columns (char.ui.columns, per character, UI/RosterModel.lua).
-- Bus: SETTINGS_CHANGED(key) after a change of an option, a look value, a main character or the columns.
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.SettingsModel, ns.modules = Model, ns.modules or {}
ns.modules.SettingsModel = Model

local type, pairs, ipairs, pcall, tostring = type, pairs, ipairs, pcall, tostring

Model.PANEL_NAME = "Azeroth Accord"

Model.OPTIONS = {
	{ key = "notifyOfficer", path = "account.settings.notifyOfficer", label = "SET_NOTIFY_OFFICER", tip = "SET_NOTIFY_OFFICER_TIP",
		group = "notifications", officersOnly = true },
	{ key = "notifyDecision", path = "account.settings.notifyDecision", label = "SET_NOTIFY_DECISION", tip = "SET_NOTIFY_DECISION_TIP",
		group = "notifications" },
	-- the floating icon (issue #529): the officers' (applications) and the guild-less player's (Guild Finder)
	{ key = "floatIcon", path = "account.settings.floatIcon", label = "SET_FLOAT_ICON", tip = "SET_FLOAT_ICON_TIP",
		group = "notifications", visible = function() return ns.FloatIconModel ~= nil and ns.FloatIconModel.Mode() ~= nil end },
	{ key = "floatPending", path = "account.settings.floatPending", label = "SET_FLOAT_PENDING", tip = "SET_FLOAT_PENDING_TIP",
		group = "notifications", visible = function() return ns.FloatIconModel ~= nil and ns.FloatIconModel.Mode() == "officer" end },
	-- the pause of the guild sync inside instances (SPEC-02 §4.8, owner 2026-12-04): in the Saved data card
	{ key = "syncPause", path = "account.settings.syncPause", label = "SET_SYNC_PAUSE", tip = "SET_SYNC_PAUSE_TIP", group = "data" },
}

local byKey = {}
for _, o in ipairs(Model.OPTIONS) do byKey[o.key] = o end
Model.OPTION = byKey

local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

local function defaultAt(path)
	local node = ns.Config and ns.Config.defaults
	for part in path:gmatch("[^.]+") do
		if type(node) ~= "table" then return nil end
		node = node[part]
	end
	return node
end

function Model.Default(key)
	local o = byKey[key]
	if not o then return nil end
	return defaultAt(o.path)   -- may be false
end

-- The saved value; an option that was never saved (or damaged) is its default.
function Model.Get(key)
	local o = byKey[key]
	if not o then return nil end
	local v = ns.Config and ns.Config:Get(o.path)
	if type(v) ~= "boolean" then return Model.Default(key) end
	return v
end

function Model.IsDefault(key) return Model.Get(key) == Model.Default(key) end

-- Saves an option. Returns true, or false and the reason (unknown option, read-only saved data, a rule).
function Model.Set(key, value)
	local o = byKey[key]
	if not o then return false, "unknown" end
	if type(value) ~= "boolean" then return false, "expected boolean" end
	local ok, why = ns.Config:Set(o.path, value)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", key)
	return true
end

-- Whether the player sees an option at all (the officer notice means nothing to a member).
function Model.Visible(key)
	local o = byKey[key]
	if not o then return false end
	if o.visible then return o.visible() == true end
	if o.officersOnly then return ns.Role ~= nil and ns.Role:IsOfficer() end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The outputs of the notices (SPEC-13 §3.2, M9.3): account.settings.notify.<module>, read by Data/Notify.lua
---------------------------------------------------------------------------------------------------------------------
-- The modules the Notices card offers choices for: the registered ones with a notice that can come out.
function Model.NoticeModules()
	local out = {}
	local N = ns.Notify
	for _, def in ipairs(N and N:Modules() or {}) do
		-- a module of a feature that is switched off (Core/Features.lua) has no row
		local there = def.feature == nil or (ns.Features ~= nil and ns.Features.On(def.feature))
		if there and N.HasOutputs(def) then out[#out + 1] = def end
	end
	return out
end

-- Whether a kind of notice has its switch in the card: not one of a feature that is switched off.
function Model.KindShown(kind)
	return kind.feature == nil or (ns.Features ~= nil and ns.Features.On(kind.feature))
end

function Model.GetOutput(module, output)
	return ns.Config ~= nil and ns.Config:Get("account.settings.notify." .. module .. "." .. output) == true
end

function Model.SetOutput(module, output, value)
	if type(value) ~= "boolean" then return false, "expected boolean" end
	local ok, why = ns.Config:Set("account.settings.notify." .. module .. "." .. output, value)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", "notify")
	return true
end

-- The switch of a kind of notice that has no option of its own (true = on).
function Model.GetKind(module, kind)
	local off = ns.Config and ns.Config:Get("account.settings.notify." .. module .. ".off")
	return not (type(off) == "table" and off[kind] == true)
end

function Model.SetKind(module, kind, on)
	local path = "account.settings.notify." .. module .. ".off"
	local old = ns.Config and ns.Config:Get(path)
	if type(old) ~= "table" or type(on) ~= "boolean" then return false, "unknown" end
	local off = {}
	for k, v in pairs(old) do off[k] = v end
	off[kind] = not on
	local ok, why = ns.Config:Set(path, off)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", "notify")
	return true
end

-- The quiet hours (SPEC-13 §4, M9.4): account.settings.quiet = { on, from, to, instances }.
function Model.GetQuiet(key)
	local v = ns.Config and ns.Config:Get("account.settings.quiet." .. key)
	if v == nil then return defaultAt("account.settings.quiet." .. key) end
	return v
end

-- Saves one of them. Returns true, or false and the reason ("same": the window would start when it ends).
function Model.SetQuiet(key, value)
	if (key == "from" and value == Model.GetQuiet("to")) or (key == "to" and value == Model.GetQuiet("from")) then
		return false, "same"
	end
	local ok, why = ns.Config:Set("account.settings.quiet." .. key, value)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", "quiet")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Appearance (M6.14, docs/specs/ui-style.md §2): the look, saved per account; UI/Theme.lua repaints on CONFIG_CHANGED
---------------------------------------------------------------------------------------------------------------------
-- key -> { path, values (the allowed strings) | nil for a boolean }. The values come from Config (THEMES, FONT_SOURCES).
Model.LOOK = {
	theme = { path = "account.settings.theme", values = ns.Config and ns.Config.THEMES or { "nebula", "aurora", "accord" } },
	effects = { path = "account.settings.effects" },
	animations = { path = "account.settings.animations" },
	guildPanel = { path = "account.settings.guildPanel" },   -- the Accord tab opens the panel in the guild window (UI/GuildTab.lua)
	windowScale = { path = "account.settings.windowScale", values = { 80, 90, 100, 110, 120, 130 } },   -- UI/Window.lua
	railLabels = { path = "account.settings.railLabels" },   -- the names under the icons of the rail (UI/Shell.lua)
	minimapButton = { path = "account.settings.minimapButton" },   -- the button by the minimap (UI/Minimap.lua)
	logos = { path = "account.settings.logos" },   -- the guilds' custom logos (Data/GuildLogo.lua, #401); off: the emblem
	font = { path = "account.settings.font", values = ns.Config and ns.Config.FONT_SOURCES or { "addon", "game" } },
	-- colour vision (ui-style §10): normal, red-green or blue-yellow; UI/Theme.lua repaints without /reload
	vision = { path = "account.settings.vision", values = ns.Config and ns.Config.VISIONS or { "normal", "rg", "by" } },
}
Model.LOOK_ORDER = { "theme", "vision", "windowScale", "effects", "animations", "railLabels", "minimapButton", "guildPanel", "logos", "font" }

local function allowed(spec, value)
	if not spec.values then return type(value) == "boolean" end
	for _, v in ipairs(spec.values) do if v == value then return true end end
	return false
end

-- The saved look value; a value never saved or damaged is its default.
function Model.GetLook(key)
	local spec = Model.LOOK[key]
	if not spec then return nil end
	local v = ns.Config and ns.Config.db and ns.Config:Get(spec.path)
	if v == nil or not allowed(spec, v) then return defaultAt(spec.path) end
	return v
end

-- Saves a look value: Config emits CONFIG_CHANGED (the theme, the effects and the font repaint at once), then
-- SETTINGS_CHANGED(key) for the pages. Returns true, or false and the reason.
function Model.SetLook(key, value)
	local spec = Model.LOOK[key]
	if not spec then return false, "unknown" end
	if not allowed(spec, value) then return false, "bad value" end
	local ok, why = ns.Config:Set(spec.path, value)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", key)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Language (SPEC-27 §4, M23.2): saved per account, used from the next load of the interface (Core/Locales.lua)
---------------------------------------------------------------------------------------------------------------------
-- The choices of the menu: Automatic first, then each language that is complete and that this client can draw, under
-- its own name, in the order of SPEC-27 §2 (LANG-30, LANG-32): { { id, text }, ... }.
function Model.LanguageChoices()
	local L, Lc = ns.L, ns.Locales
	local list = { { id = "auto", text = L["SET_LANG_AUTO"] } }
	if not Lc then return list end
	for _, lang in ipairs(Lc.LANGS) do
		if Lc.Offered(lang.code) then list[#list + 1] = { id = lang.code, text = lang.name, script = lang.script } end   -- LANG-34
	end
	return list
end

-- The saved choice: "auto" or a table code; one that is not offered (now) reads as "auto".
function Model.GetLanguage()
	local v = ns.Config and ns.Config.db and ns.Config:Get("account.settings.language")
	if type(v) ~= "string" or v == "auto" then return "auto" end
	if ns.Locales and ns.Locales.Offered(v) then return v end
	return "auto"
end

-- Saves the choice. Returns true, or false and the reason ("not offered": incomplete or not drawable).
function Model.SetLanguage(code)
	if code ~= "auto" and not (ns.Locales and ns.Locales.Offered(code)) then return false, "not offered" end
	local ok, why = ns.Config:Set("account.settings.language", code)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", "language")
	return true
end

-- The table the next load will use, and whether it differs from the one in use now (a reload is needed, LANG-33).
function Model.LanguageAfterReload()
	local Lc = ns.Locales
	if not Lc then return "enUS", false end
	local code = Lc.Pick(Model.GetLanguage())
	return code, code ~= Lc.current
end

-- "Game: Deutsch. Accord: English." (LANG-30): the client's language and the one in use.
function Model.LanguageLine()
	local Lc = ns.Locales
	local client = type(GetLocale) == "function" and GetLocale() or "enUS"
	local game = Lc and Lc.CLIENT_MAP[client] and Lc.Name(Lc.CLIENT_MAP[client]) or tostring(client)
	return ns.L["SET_LANG_NOW"]:format(game, Lc and Lc.Name(Lc.current) or "English")
end

---------------------------------------------------------------------------------------------------------------------
-- Main character (Data/Accounts.lua)
---------------------------------------------------------------------------------------------------------------------
-- The characters the player may pick as main, the chosen one first-marked: { { guid, name, level, classID, isMain }, ... }.
function Model.MainChoices()
	local A = ns.Accounts
	local out = {}
	if not A then return out end
	local main = A:Main()
	for _, e in ipairs(A:OwnChars()) do
		out[#out + 1] = { guid = e.guid, name = e.name, level = e.level, classID = e.classID, isMain = e.guid == main }
	end
	return out
end

function Model.SetMain(guid)
	local A = ns.Accounts
	if not A then return false, "unavailable" end
	local ok, why = A:SetMain(guid)
	if ok then emit("SETTINGS_CHANGED", "main") end
	return ok, why
end

---------------------------------------------------------------------------------------------------------------------
-- Roster columns (UI/RosterModel.lua, saved per character)
---------------------------------------------------------------------------------------------------------------------
-- { { id, label, on, always }, ... } for the columns that exist now.
function Model.ColumnChoices()
	local RM = ns.RosterModel
	local view = ns.RosterView
	if not (RM and view and view.Model) then return {} end
	local model = view:Model()
	local out = {}
	for _, c in ipairs(RM.COLUMNS) do
		if RM.ColumnOn(c) then
			out[#out + 1] = { id = c.id, label = c.label, on = model:HasColumn(c.id), always = c.always == true }
		end
	end
	return out
end

function Model.ToggleColumn(id)
	local view = ns.RosterView
	if not (view and view.Model) then return false end
	local model = view:Model()
	local def = ns.RosterModel and ns.RosterModel.COLUMN[id]
	if not def or def.always then return false end
	model:ToggleColumn(id)
	model:Save()
	if view.Changed then view:Changed(true) end
	emit("SETTINGS_CHANGED", "columns")
	return true
end

function Model.ResetColumns()
	local view = ns.RosterView
	if not (view and view.Model) then return false end
	local model = view:Model()
	model:SetColumns(model:DefaultColumns())
	model:Save()
	if view.Changed then view:Changed(true) end
	emit("SETTINGS_CHANGED", "columns")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- How long an on-screen notice stays (#491): account.settings.toastSeconds; 0 = until it is closed
---------------------------------------------------------------------------------------------------------------------
Model.TOAST_SECONDS = { 4, 6, 10, 0 }
local TOAST_PATH = "account.settings.toastSeconds"

function Model.GetToastSeconds()
	local v = ns.Config and ns.Config.db and ns.Config:Get(TOAST_PATH)
	for _, s in ipairs(Model.TOAST_SECONDS) do if v == s then return s end end
	return defaultAt(TOAST_PATH)
end

function Model.SetToastSeconds(value)
	local known = false
	for _, s in ipairs(Model.TOAST_SECONDS) do known = known or value == s end
	if not known then return false, "bad value" end
	local ok, why = ns.Config:Set(TOAST_PATH, value)
	if not ok then return false, why end
	emit("SETTINGS_CHANGED", "toast")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Restore defaults (#491): one card at a time, only settings the player can change there, never data
---------------------------------------------------------------------------------------------------------------------
-- Each card is a list of entries { changed = function() -> bool, restore = function() -> ok, why }.
local ENTRIES = {}

local function option(o)
	return { changed = function() return not Model.IsDefault(o.key) end,
		restore = function() return Model.Set(o.key, Model.Default(o.key)) end }
end

-- A value written straight at its path.
local function setting(path, current)
	return { changed = function() return current() ~= defaultAt(path) end,
		restore = function() return ns.Config:Set(path, defaultAt(path)) end }
end

local function optionsOf(group, out)
	for _, o in ipairs(Model.OPTIONS) do
		if o.group == group and Model.Visible(o.key) then out[#out + 1] = option(o) end
	end
	return out
end

function ENTRIES.look()
	local out = {}
	for _, key in ipairs(Model.LOOK_ORDER) do
		local path = Model.LOOK[key].path
		out[#out + 1] = { changed = function() return Model.GetLook(key) ~= defaultAt(path) end,
			restore = function() return Model.SetLook(key, defaultAt(path)) end }
	end
	out[#out + 1] = { changed = function() return Model.GetLanguage() ~= "auto" end,
		restore = function() return Model.SetLanguage("auto") end }
	return out
end

-- The Notices card: the options it shows; with the switch `actions`, also the outputs and kinds of each module, the
-- quiet hours, and the duration and place of the on-screen notices.
function ENTRIES.notices()
	local out = optionsOf("notifications", {})
	if not (ns.Notify and ns.Notify.Enabled()) then return out end
	for _, def in ipairs(Model.NoticeModules()) do
		local module = def.id
		for _, output in ipairs(def.outputs or ns.Notify.OUTPUTS) do
			local default = defaultAt("account.settings.notify." .. module .. "." .. output) == true
			out[#out + 1] = { changed = function() return Model.GetOutput(module, output) ~= default end,
				restore = function() return Model.SetOutput(module, output, default) end }
		end
		for _, k in ipairs(def.kinds) do
			if not k.option and k.level ~= "quiet" and k.off and Model.KindShown(k) then
				out[#out + 1] = { changed = function() return not Model.GetKind(module, k.id) end,
					restore = function() return Model.SetKind(module, k.id, true) end }
			end
		end
	end
	-- `from` and `to` are written straight: SetQuiet would refuse a value equal to the other end's old one
	for _, key in ipairs({ "on", "from", "to", "instances" }) do
		out[#out + 1] = setting("account.settings.quiet." .. key, function() return Model.GetQuiet(key) end)
	end
	out[#out + 1] = setting(TOAST_PATH, Model.GetToastSeconds)
	out[#out + 1] = { changed = function() return ns.Toast ~= nil and ns.Toast:Moved() end,
		restore = function() return ns.Toast:ResetPosition() end }
	return out
end

local function columnsChanged()
	local model = ns.RosterView:Model()
	local default = {}
	for _, id in ipairs(model:DefaultColumns()) do default[id] = true end
	for _, c in ipairs(ns.RosterModel.COLUMNS) do
		if ns.RosterModel.ColumnOn(c) and model:HasColumn(c.id) ~= (default[c.id] == true) then return true end
	end
	return false
end

function ENTRIES.columns()
	if not (ns.RosterModel and ns.RosterView and ns.RosterView.Model) then return {} end
	return { { changed = columnsChanged, restore = function() return Model.ResetColumns() end } }
end

function ENTRIES.data() return optionsOf("data", {}) end

-- Whether everything the card `group` ("look", "notices", "columns", "data") holds is at its default.
function Model.IsGroupDefault(group)
	for _, e in ipairs(ENTRIES[group] and ENTRIES[group]() or {}) do
		if e.changed() then return false end
	end
	return true
end

-- Puts back the defaults of that card. Returns true, or false and the reason (read-only saved data).
function Model.RestoreGroup(group)
	if not ENTRIES[group] then return false, "unknown" end
	local failed
	for _, e in ipairs(ENTRIES[group]()) do
		if e.changed() then
			local ok, why = e.restore()
			if not ok then failed = why or "?" end
		end
	end
	emit("SETTINGS_CHANGED", group)
	if failed then return false, failed end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Sizes of the saved data (SPEC-01 §4, SPEC-09 §5)
---------------------------------------------------------------------------------------------------------------------
-- A size as the page says it: "512 B", "12.3 KB", "1.2 MB".
function Model.FormatBytes(bytes)
	bytes = tonumber(bytes) or 0
	if bytes < 1024 then return ("%d B"):format(bytes) end
	if bytes < 1024 * 1024 then return ("%.1f KB"):format(bytes / 1024) end
	return ("%.1f MB"):format(bytes / 1024 / 1024)
end

-- The numbers behind the "Saved data" card: { account = bytes, char = bytes, guilds = number of guilds held, guild =
-- bytes of the current guild or nil, parts = { { name, bytes, records }, ... } }. `records` is the number of records of a
-- store set (the data sets of SPEC-03), nil for other tables. Estimates of the saved file, not measured on disk.
function Model.Sizes()
	local C = ns.Config
	local out = { account = 0, char = 0, guilds = 0, parts = {} }
	if not (C and C.db) then return out end
	out.account = C.EstimateSize(C.db.account or {})
	out.char = C.EstimateSize(C.db.char or {})
	for _ in pairs(C.db.account and C.db.account.guilds or {}) do out.guilds = out.guilds + 1 end
	local GK = ns.GuildKey
	if not GK then return out end
	local parts, total = GK:SizeParts()
	if not parts then return out end
	out.guild = total
	local data = GK:Data()
	local sets = data and data.store and data.store.sets
	for _, p in ipairs(parts) do
		if p.name == "store" and type(sets) == "table" then
			-- the store is the bulk of the data: one line per data set instead of one for the whole store
			for _, set in ipairs(ns.Store and ns.Store.SET_ORDER or {}) do
				local records = sets[set]
				if type(records) == "table" and ns.Store.IsActive(set) then
					local n = 0
					for _ in pairs(records) do n = n + 1 end
					out.parts[#out.parts + 1] = { name = set, bytes = C.EstimateSize(records), records = n }
				end
			end
		else
			out.parts[#out.parts + 1] = { name = p.name, bytes = p.bytes }
		end
	end
	table.sort(out.parts, function(a, b)
		if a.bytes ~= b.bytes then return a.bytes > b.bytes end
		return a.name < b.name
	end)
	return out
end

-- Clears what the addon holds about the current guild (GuildKey:Clear keeps what only this computer knows: the notary's
-- salts, the account's likes memory, the bank money history and the notices already seen; the history of notices goes). Returns the bytes freed, or false and the reason.
function Model.ClearGuildData()
	local GK = ns.GuildKey
	if not GK then return false, "unavailable" end
	local freed, why = GK:Clear()
	if freed == false then return false, why end
	emit("SETTINGS_CHANGED", "clear")
	return freed
end

---------------------------------------------------------------------------------------------------------------------
-- The panel in the game's Settings window
---------------------------------------------------------------------------------------------------------------------
-- Registers a canvas category when the client has the API; `makeFrame(name)` is called only then and returns the canvas
-- frame. Never raises. Returns true, or false and why: "unavailable" (no Settings API) or "failed".
function Model.RegisterPanel(makeFrame, api)
	if Model.category then return true end
	api = api or (ns.Compat and ns.Compat.Resolve("Settings"))
	if type(api) ~= "table" or type(api.RegisterCanvasLayoutCategory) ~= "function"
		or type(api.RegisterAddOnCategory) ~= "function" then
		Model.panelStatus = "unavailable"
		return false, "unavailable"
	end
	local ok, category = pcall(function()
		local frame = makeFrame(Model.PANEL_NAME)
		local cat = api.RegisterCanvasLayoutCategory(frame, Model.PANEL_NAME)
		api.RegisterAddOnCategory(cat)
		return cat
	end)
	if not ok or not category then
		Model.panelStatus = "failed"
		return false, "failed"
	end
	Model.category, Model.api, Model.panelStatus = category, api, "registered"
	return true
end

-- Opens the game's Settings window on our panel. Returns false when there is none.
function Model.OpenPanel()
	local api, category = Model.api, Model.category
	if not (api and category and type(api.OpenToCategory) == "function") then return false end
	local id = category.GetID and category:GetID() or category.ID or category
	return pcall(api.OpenToCategory, id) and true or false
end

function Model.DebugLines()
	local parts = {}
	for _, o in ipairs(Model.OPTIONS) do
		parts[#parts + 1] = ("%s=%s%s"):format(o.key, tostring(Model.Get(o.key)), Model.IsDefault(o.key) and "" or " (changed)")
	end
	return { "Settings: " .. table.concat(parts, ", ") .. "; game panel: " .. tostring(Model.panelStatus or "not tried") }
end

if ns.addon then
	ns.addon.SettingsModel = Model
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Settings", function() return Model.DebugLines() end) end
end
