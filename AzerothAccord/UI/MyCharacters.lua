-- MyCharactersView: "My characters", the first page of the Personal destination (M19.2; SPEC-23 §2, §5; ui-style §9.9,
-- §9.11). Lua 5.1.
-- One row per character of this WoW account, on every realm, Alliance and Horde, in the guild or not: Name (in its class
-- colour, the logged-in one marked), Level, Faction, Realm, Guild, Gold, Bags (free / all), Professions (levels and the
-- recipes read), Rested, Seen. Every column sorts. Above the table the account's total gold; every value shows its age:
-- a cell read more than 7 days ago has the warning colour, one never read says so in the secondary colour (Q110), and the
-- tooltip of a row gives the age of every part with what to do for one never read. A click selects a row: Hide (Show
-- for a hidden one) and Delete (a second click confirms; never the logged-in character) act on it; the chip Show hidden
-- lists the hidden ones too. Everything here stays on this computer (SPEC-23 PER-01).
--   View.NameText(row), .LevelText, .ItemLevelText, .FactionText, .GuildText, .GoldText, .BagsText, .BankText, .MailText, .ProfsText, .RestText, .SeenText
--   View.AgeToken(at, t)      "warn" older than 7 days, "text-3" never read, else nil
--   View.TipLines(row)        the tooltip: race and class, then each part with its age
--   View.TotalText(rows)      "Total: 12g 34s · 3 characters"
--   View:Select(guid), :PressHide(), :PressDelete(), :ShowHidden(on), :Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.MyCharactersView, ns.modules = View, ns.modules or {}
ns.modules.MyCharactersView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, concat, floor, max = type, ipairs, tostring, table.concat, math.floor, math.max

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 44
View.FOOT_HEIGHT = 40
View.OLD_DAYS = 7          -- a part older than this has the warning colour (SPEC-23 §5, Q110)
View.AGE_TICK = 60
-- what to do for a part never read (SPEC-23 §5)
View.HOW = { il = "MYCH_HOW_IL", bank = "MYCH_HOW_BANK", mail = "MYCH_HOW_MAIL", recipes = "MYCH_HOW_RECIPES" }

View.search = ""
View.showHidden = false
View.selected = nil        -- the GUID of the selected row
View.armed = nil           -- "delete": the first click was made

local DAY = 86400
local function M() return ns.MyCharacters end
local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end
local function age(at, t) return ns.Provenance.AgeText(max(0, (t or now()) - at)) end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.AgeToken(at, t)
	if type(at) ~= "number" then return "text-3" end
	if (t or now()) - at > View.OLD_DAYS * DAY then return "warn" end
	return nil
end

function View.NameText(row)
	local name = escape(row.name or "?")
	if row.isSelf then name = name .. " " .. L["MYCH_YOU"] end
	if row.hidden then name = name .. " " .. L["MYCH_HIDDEN_MARK"] end
	return name
end

function View.LevelText(row) return row.level and tostring(row.level) or "?" end

-- The average item level read by this computer (#504); never the guild's value: it works without a guild too.
function View.ItemLevelText(row)
	if type(row.il) ~= "number" then return L["MYCH_NEVER"] end
	return tostring(row.il)
end

function View.FactionText(row)
	if row.faction == "Alliance" then return L["MYCH_ALLIANCE"] end
	if row.faction == "Horde" then return L["MYCH_HORDE"] end
	return "?"
end

function View.GuildText(row)
	if row.guild == "" then return L["MYCH_NO_GUILD"] end
	if type(row.guild) ~= "string" then return "?" end
	local _, name = ns.GuildKey.Split(row.guild)
	return escape(name or row.guild)
end

function View.GoldText(row)
	if type(row.money) ~= "number" then return L["MYCH_NEVER"] end
	return ns.BankView and ns.BankView.MoneyText(row.money) or tostring(row.money)
end

function View.BagsText(row)
	if type(row.slots) ~= "number" then return L["MYCH_NEVER"] end
	return L["MYCH_BAGS"]:format(row.free or 0, row.slots)
end

-- The bank is read only when it is opened: never read says so, it is never 0 free (#514).
function View.BankText(row)
	if type(row.bankSlots) ~= "number" then return L["MYCH_NEVER"] end
	return L["MYCH_BAGS"]:format(row.bankFree or 0, row.bankSlots)
end

-- How old the last reading of the mailbox is; the mail is read only when the mailbox is opened (#514).
function View.MailText(row, t)
	if type(row.mailAt) ~= "number" then return L["MYCH_NEVER"] end
	return age(row.mailAt, t)
end

-- "Alchemy 250 (84) · Herbalism 300": the recipes read in brackets; secondary professions after the primary ones.
function View.ProfsText(row, short)
	if type(row.profsAt) ~= "number" then return L["MYCH_NEVER"] end
	if #(row.profs or {}) == 0 then return L["MYCH_NO_PROFS"] end
	local out = {}
	for _, p in ipairs(row.profs) do
		if not short or p.primary then
			local text = ("%s %d"):format(escape(p.name or "?"), p.rank or 0)
			if p.recipes then text = text .. " " .. L["MYCH_RECIPES_SHORT"]:format(p.recipes) end
			out[#out + 1] = text
		end
	end
	if #out == 0 then return L["MYCH_NO_PROFS"] end
	return concat(out, " · ")
end

function View.RestText(row, t)
	local pct, why = M().RestNow(row, t)
	if why == "max" then return L["MYCH_REST_MAX"] end
	if not pct then return L["MYCH_NEVER"] end
	local _, estimated = M().RestNow(row, t)
	local text = (estimated and L["MYCH_REST_ABOUT"] or L["MYCH_REST_PCT"]):format(pct)
	if row.rest and row.rest.resting then text = text .. " " .. L["MYCH_REST_INN"] end
	return text
end

function View.SeenText(row, t)
	if row.isSelf then return L["MYCH_ONLINE"] end
	if type(row.seen) ~= "number" then return L["MYCH_NEVER"] end
	return age(row.seen, t)
end

function View.TotalText(rows)
	local copper, unknown, mail = M().Total(rows)
	local function money(c) return ns.BankView and ns.BankView.MoneyText(c) or tostring(c) end
	local text
	if mail > 0 then text = L["MYCH_TOTAL_MAIL"]:format(money(copper), money(mail), #rows)
	else text = L["MYCH_TOTAL"]:format(money(copper), #rows) end
	if unknown > 0 then text = text .. " · " .. L["MYCH_TOTAL_UNKNOWN"]:format(unknown) end
	return text
end

local PART_LABEL = { il = "MYCH_PART_IL", money = "MYCH_PART_MONEY", slots = "MYCH_PART_SLOTS", bags = "MYCH_PART_BAGS",
	bank = "MYCH_PART_BANK", mail = "MYCH_PART_MAIL", profs = "MYCH_PART_PROFS", recipes = "MYCH_PART_RECIPES",
	rest = "MYCH_PART_REST", cooldowns = "MYCH_PART_COOLDOWNS", saved = "MYCH_PART_SAVED",
	reps = "MYCH_PART_REPS", currencies = "MYCH_PART_CURRENCIES", quests = "MYCH_PART_QUESTS" }

function View.TipLines(row)
	local t = now()
	local out = { View.NameText(row) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	local who = {}
	if row.race then who[#who + 1] = escape(row.race) end
	if row.classFile then
		who[#who + 1] = ns.Roster and ns.Roster.ClassName and ns.Roster.ClassName(row.classFile) or row.classFile
	end
	if #who > 0 then add(concat(who, " ")) end
	if row.faction == nil then add(L["MYCH_SEEDED"], "text-3") end
	if row.mailMoney then
		local money = ns.BankView and ns.BankView.MoneyText(row.mailMoney) or tostring(row.mailMoney)
		add(L["MYCH_TIP_MAIL_MONEY"]:format(money, age(row.mailMoneyAt or t, t)), "text-1")
	end
	for _, a in ipairs(row.ages or {}) do
		local label = PART_LABEL[a.part] and L[PART_LABEL[a.part]] or a.part
		if type(a.at) == "number" then
			add(L["MYCH_PART_AGE"]:format(label, age(a.at, t)), View.AgeToken(a.at, t) or "text-2")
		else
			local how = View.HOW[a.part] and L[View.HOW[a.part]]
			add(ns.Locales.Sentences(L["MYCH_PART_NEVER"]:format(label), how), "text-3")
		end
	end
	for _, p in ipairs(row.profs or {}) do
		if p.recipes and p.recipesAt then
			add(L["MYCH_RECIPES_AGE"]:format(escape(p.name or "?"), p.recipes, age(p.recipesAt, t)), View.AgeToken(p.recipesAt, t) or "text-2")
		elseif p.primary then
			add(L["MYCH_RECIPES_NEVER"]:format(escape(p.name or "?")), "text-3")
		end
	end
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
	local out = {}
	local needle = self.search ~= "" and Fold(self.search) or nil
	for _, r in ipairs(M() and M():Rows({ hidden = self.showHidden }) or {}) do
		if not needle or Fold((r.name or "")):find(needle, 1, true) or Fold(View.GuildText(r)):find(needle, 1, true)
			or Fold(ns.Compat.ShownRealm(r.realm) or ""):find(needle, 1, true) then
			out[#out + 1] = r
		end
	end
	return out
end

local function selectedRow()
	for _, r in ipairs(View.rows or {}) do if r.guid == View.selected then return r end end
	return nil
end

function View:Select(guid)
	if self.selected ~= guid then self.selected, self.armed, self.status = guid, nil, nil end
	self:Redraw()
end

function View:ShowHidden(on)
	self.showHidden = on and true or false
	self:Redraw()
end

-- Hide or show the selected character again (only on this computer).
function View:PressHide()
	local row = selectedRow()
	if not row or row.demo then return false end
	local ok = ns.Characters:Hide(row.guid, not row.hidden)
	if ok and not row.hidden and not self.showHidden then self.selected = nil end
	self.armed = nil
	self:Redraw()
	return ok
end

-- Delete: the first click asks, the second removes the character and everything Accord kept of it (SPEC-23 §3.6).
function View:PressDelete()
	local row = selectedRow()
	if not row or row.demo then return false, "missing" end
	if row.isSelf then return false, "self" end
	if self.armed ~= "delete" then
		self.armed = "delete"
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local ok, why = ns.Characters:Delete(row.guid)
	if ok then self.selected = nil end
	self:Redraw()
	return ok, why
end

function View:Open()
	if not (M() and M().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("characters") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
-- A cell whose part is old or never read takes the warning or the secondary colour.
local function aged(atOf, base)
	return function(r) return View.AgeToken(atOf(r)) or base end
end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	local list = {
		col("name", "MYCH_COL_NAME", { flex = 1.2, text = View.NameText, value = function(r) return r.name end,
			render = function(cell, r)
				cell:SetText(View.NameText(r))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("level", "MYCH_COL_LEVEL", { width = 48, align = "RIGHT", mono = true, text = View.LevelText,
			value = function(r) return r.level end, token = function() return "text-1" end }),
		col("il", "MYCH_COL_IL", { width = 72, align = "RIGHT", mono = true, text = View.ItemLevelText,
			value = function(r) return r.il end, token = aged(function(r) return r.ilAt end, "text-1") }),
		col("faction", "MYCH_COL_FACTION", { width = 80, text = View.FactionText, token = function() return "text-2" end }),
		col("realm", "MYCH_COL_REALM", { width = 80, text = function(r) return escape(r.realm or "?") end,
			value = function(r) return r.realm end, token = function() return "text-2" end }),
		col("guild", "MYCH_COL_GUILD", { flex = 1, text = View.GuildText,
			value = function(r) return r.guild == "" and "~" or View.GuildText(r) end,
			token = function(r) return r.guild == "" and "text-3" or "text-2" end }),
		col("gold", "MYCH_COL_GOLD", { width = 112, align = "RIGHT", mono = true, text = View.GoldText,
			value = function(r) return r.money end, token = aged(function(r) return r.moneyAt end, "text-1") }),
		col("bags", "MYCH_COL_BAGS", { width = 64, align = "RIGHT", mono = true, text = View.BagsText,
			value = function(r) return r.free end, token = aged(function(r) return r.slotsAt end, "text-2") }),
		col("bank", "MYCH_COL_BANK", { width = 72, align = "RIGHT", mono = true, text = View.BankText,
			value = function(r) return r.bankFree end, token = aged(function(r) return r.bankAt end, "text-2") }),
		col("mail", "MYCH_COL_MAIL", { width = 84, text = function(r) return View.MailText(r) end,
			value = function(r) return r.mailAt end, token = aged(function(r) return r.mailAt end, "text-2") }),
		col("profs", "MYCH_COL_PROFS", { flex = 1.6, text = function(r) return View.ProfsText(r) end,
			value = function(r) return r.profs and r.profs[1] and r.profs[1].rank end,
			token = aged(function(r) return r.profsAt end, "text-2") }),
		col("rest", "MYCH_COL_REST", { width = 80, text = function(r) return View.RestText(r) end,
			value = function(r) return (M().RestNow(r)) end, token = aged(function(r) return r.restAt end, "text-2") }),
		col("seen", "MYCH_COL_SEEN", { width = 90, text = function(r) return View.SeenText(r) end,
			value = function(r) return r.isSelf and math.huge or r.seen end,
			token = function(r) return r.isSelf and "text-1" or (View.AgeToken(r.seen) or "text-2") end }),
	}
	-- without realms there is no realm to show, and the names get its room
	for i, c in ipairs(list) do if c.id == "realm" and ns.Compat.Player.NoRealms() then table.remove(list, i) break end end
	return list
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

function View.build(f)
	View.frame = f
	f.total = Widgets.Text(f, "title-medium", "text-1", "LEFT")
	f.total:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -12)
	f.total:SetWordWrap(false)
	f.hidden = Widgets.Chip(f, { text = L["MYCH_SHOW_HIDDEN"], icon = ns.Assets.ActionIcon("MYCH_SHOW_HIDDEN"),
		onClick = function() View:ShowHidden(not View.showHidden) end })
	f.hidden:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	f.total:SetPoint("RIGHT", f.hidden, "LEFT", -12, 0)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.characters", sort = { id = "level", desc = true }, rowSetup = setupRow,
		isSelected = function(d) return d.guid == View.selected end,
		onRowClick = function(d) View:Select(d.guid) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.delete = Widgets.Button(f, { icon = ns.Assets.ActionIcon("MYCH_DELETE"), text = L["MYCH_DELETE"], style = "text", dense = true,
		onClick = function() View:PressDelete() end })
	f.delete:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 4)
	f.hide = Widgets.Button(f, { icon = ns.Assets.ActionIcon("MYCH_HIDE"), text = L["MYCH_HIDE"], style = "tonal", dense = true,
		onClick = function() View:PressHide() end })
	f.hide:SetPoint("RIGHT", f.delete, "LEFT", -8, 0)
	f.note = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 12)
	f.note:SetPoint("RIGHT", f.hide, "LEFT", -12, 0)
	f.note:SetWordWrap(false)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("person"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
end

function View.refresh(f)
	local list = View:Rows()
	View.rows = list
	local row = selectedRow()
	if not row then View.selected, View.armed = nil, nil end
	say(f.total, View.TotalText(list), "text-1")
	f.hidden:SetSelected(View.showHidden)
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "MYCH_NO_MATCH" or "MYCH_EMPTY"]) end
	f.table:SetData(list, true)
	local actions = row ~= nil and not row.demo
	f.hide:SetShown(actions)
	f.delete:SetShown(actions and not row.isSelf)
	if actions then
		f.hide:SetLabel(L[row.hidden and "MYCH_SHOW" or "MYCH_HIDE"])
		f.delete:SetLabel(L[View.armed == "delete" and "MYCH_CONFIRM" or "MYCH_DELETE"])
	end
	local note, token = L["MYCH_NOTE"], "text-3"
	if View.armed == "delete" and row then
		note, token = L["MYCH_ASK_DELETE"]:format(escape(row.name or "?")), "warn"
	elseif actions and row.isSelf then
		note = L["MYCH_SELF_NOTE"]
	end
	say(f.note, note, token)
	View.drawn = (View.drawn or 0) + 1
end

-- The ages move on while the page shows.
local function tick(on)
	if on and not View.ticker then
		View.ticker = ns.Compat.NewTicker(View.AGE_TICK, function() View:Changed() end)
	elseif not on and View.ticker then
		View.ticker:Cancel()
		View.ticker = nil
	end
end

if ns.Shell then
	ns.Shell:RegisterView("characters", { label = L["VIEW_MYCH"], order = 75, dest = "personal", search = true, guildless = true,
		visible = function() return M() ~= nil and M().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() tick(true) View:Redraw() end)
			f:SetScript("OnHide", function() tick(false) View.armed = nil end)
			tick(true)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.MyCharactersView = View
	if ns.Bus then
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
		ns.Bus:On("INVENTORY_CHANGED", function() View:Changed() end)
	end
end
