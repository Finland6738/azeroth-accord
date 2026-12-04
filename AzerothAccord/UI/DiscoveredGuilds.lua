-- DiscoveredView: the page *Discovered guilds* of the guild-less home (M20.5; SPEC-25 §9.3, §11; DIS-08; SPEC-10 Q147,
-- Q173-Q180). Lua 5.1.
-- One row per guild this player discovered (Data/Discovered.lua: kept on this computer, never sent): emblem, name,
-- faction, commitment, activities, recruitment, requirements met or not (the icon and the word), discovered (date),
-- updated (age, in the warning colour after 30 days). Every column sorts (ui-style §9.9); a click on a row opens the
-- guild's profile on *Discover*; *Remove* takes a row out at the second click. Above the table the filters of Guild
-- Finder's model (UI/DiscoverModel.lua), all off by default, and *Reset*. No whisper anywhere (DIS-06).
-- With the switch `catalog` on (M24.5, SPEC-25 §16.6, SPEC-10 Q275, Q278) the page is *Find a guild*: the segment *All ·
-- Discovered · Catalogue* above the filters, which work on every kind of row; a guild that arrived on its own has
-- `campaign` and the word *Catalogue* and no logo in the list; the line under the filters says how many arrived since the
-- last look; a guild removed does not come back on its own. The page never asks anything of anybody, no logo either.
--   View:Rows(), View:SetFilter(id, value), View:ToggleFilter(id), View:ResetFilters(), View:Remove(id) (two clicks),
--   View:SetSegment(id), View:Look() / View:Leave() (the page opens and closes: what is new counts from the look before)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.DiscoveredView, ns.modules = View, ns.modules or {}
ns.modules.DiscoveredView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, max, min, floor = type, ipairs, pairs, tostring, math.max, math.min, math.floor

View.ROW_HEIGHT = 36
View.EMBLEM = 28
View.CHIP_HEIGHT = 32
View.SELECT_WIDTH = 150
View.COL_REMOVE = 112
View.COL_SOURCE = 112
View.ICONS = { catalog = "campaign" }   -- a guild that arrived on its own (docs/specs/ui-icons.md)

local function M() return ns.DiscoverModel end
local function PM() return ns.ProfileEditorModel end
local function E() return ns.ProfileEnums end
local function Dd() return ns.Discovered end
local function now() return ns.Compat.ServerTime() end
local function catalog() return ns.Discovery ~= nil and ns.Discovery.CatalogEnabled() end

View.filters = nil    -- the state of the filters, for the session (Q177)
View.armed = nil      -- the id of the row whose Remove asks for its second click
View.segment = "all"  -- "all" | "discovered" | "catalog", for the session (Find a guild)
View.since = nil      -- the look before this one: what arrived on its own later is new

function View.Visible() return ns.DiscoverView ~= nil and ns.DiscoverView.Visible() end

function View:Filters()
	if not self.filters then self.filters = M().Defaults() end
	return self.filters
end

function View:SetFilter(id, value)
	local s = {}
	for k, v in pairs(self:Filters()) do s[k] = v end
	s[id] = value
	self.filters = M().Sanitize(s, M().Player())
	self:Redraw()
end

function View:ToggleFilter(id) self:SetFilter(id, not self:Filters()[id]) end

function View:ResetFilters()
	self.filters = M().Reset()
	self:Redraw()
end

function View:SetSegment(id)
	for _, s in ipairs(M().SEGMENTS) do
		if s == id then
			self.segment, self.armed = id, nil
			self:Redraw()
			return true
		end
	end
	return false
end

-- The rows shown, how many guilds the segment holds, the entries of the whole list.
function View:Rows()
	local entries = Dd() and Dd():List() or {}
	local on = catalog()
	local rows = M().Rows(entries, { player = M().Player(), now = now(), offset = PM().LocalOffset(), state = self:Filters(),
		catalog = on, segment = self.segment })
	local total = #entries
	if on and self.segment ~= "all" then
		total = 0
		for _, e in ipairs(entries) do if M().InSegment(e, self.segment) then total = total + 1 end end
	end
	return rows, total, entries
end

-- The page opens: what is new is counted from the look before. It closes: what arrived meanwhile was seen.
function View:Look()
	if self.looking or not (catalog() and Dd()) then return end
	self.looking, self.since = true, Dd():Look()
end

function View:Leave()
	if not self.looking then return end
	self.looking = false
	if Dd() then Dd():Look() end
end

-- What the line under the filters says: how many rows of how many, and the guilds new since the last look.
function View.CountText(shown, total, entries, since)
	local text = total > 0 and L["DISC_LIST_COUNT"]:format(shown, total) or ""
	local new = catalog() and M().NewCount(entries, since) or 0
	if new > 0 then
		local line = new == 1 and L["DISC_NEW_ONE"] or L["DISC_NEW_MANY"]:format(new)
		text = text == "" and line or (text .. " · " .. line)
	end
	return text
end

-- The empty list says why and what to do next (SPEC-25 §11): no guild at all, none of this kind, none past the filters.
function View.EmptyText(shown, total, all)
	if shown > 0 then return nil end
	if not catalog() then return L[total == 0 and "DISC_LIST_EMPTY" or "DISC_LIST_NO_MATCH"] end
	if all == 0 then return L["DISC_FIND_EMPTY"] end
	if total == 0 then
		return L[View.segment == "catalog" and "DISC_FIND_EMPTY_CATALOGUE" or "DISC_FIND_EMPTY_DISCOVERED"]
	end
	return L["DISC_LIST_NO_MATCH"]
end

-- Remove: the first click asks (the button says Confirm), the second takes the row out.
function View:Remove(id)
	if self.armed ~= id then
		self.armed = id
		self:Redraw()
		return false, "armed"
	end
	self.armed = nil
	local done = Dd() and Dd():Remove(id) or false
	self:Redraw()
	return done
end

---------------------------------------------------------------------------------------------------------------------
-- The filters
---------------------------------------------------------------------------------------------------------------------
-- The choices of a select whose value is one bit of a mask: "Any …" (0) first.
local function maskChoices(anyKey, list)
	local out = { { id = 0, text = L[anyKey] } }
	for _, c in ipairs(list) do out[#out + 1] = c end
	return out
end

function View.Choices(id)
	if id == "roles" then
		local out = {}
		for _, r in ipairs(E().ROLES) do out[#out + 1] = { id = r.bit, text = E().RoleLabel(r.bit) } end
		return maskChoices("DISC_F_ROLE_ANY", out)
	elseif id == "langs" then
		local out = {}
		for _, i in ipairs(E().LanguageOrder()) do out[#out + 1] = { id = E().LanguageBit(i), text = E().LanguageLabel(i) } end
		return maskChoices("DISC_F_LANG_ANY", out)
	elseif id == "paces" then
		local out = {}
		for v = 1, E().PACE_COUNT do out[#out + 1] = { id = 2 ^ (v - 1), text = E().PaceLabel(v) } end
		return maskChoices("DISC_F_PACE_ANY", out)
	elseif id == "acts" then
		local out = {}
		for _, a in ipairs(E().ACTIVITIES) do out[#out + 1] = { id = 2 ^ (a.id - 1), text = E().ActivityLabel(a.id) } end
		return maskChoices("DISC_F_ACT_ANY", out)
	elseif id == "days" then
		local out = {}
		for d = 1, 7 do out[#out + 1] = { id = 2 ^ (d - 1), text = PM().DayLong(d) } end
		return maskChoices("DISC_F_DAY_ANY", out)
	elseif id == "timeFrom" or id == "timeTo" then
		local from = id == "timeFrom"
		local out = { { id = -1, text = L[from and "DISC_F_FROM_ANY" or "DISC_F_TO_ANY"] } }
		for _, c in ipairs(PM().TimeChoices()) do
			out[#out + 1] = { id = c.id, text = L[from and "DISC_F_FROM_AT" or "DISC_F_TO_AT"]:format(c.text) }
		end
		return out
	end
	return {}
end

View.CHIPS = { { id = "recruiting", key = "DISC_F_RECRUITING" }, { id = "myClass", key = "DISC_F_MY_CLASS" },
	{ id = "reqs", key = "DISC_F_REQS" }, { id = "newb", key = "DISC_F_NEWB" } }
View.SELECTS = { { id = "roles", key = "DISC_F_ROLE" }, { id = "langs", key = "DISC_F_LANG" },
	{ id = "paces", key = "DISC_F_PACE" }, { id = "acts", key = "DISC_F_ACT" }, { id = "days", key = "DISC_F_DAY" },
	{ id = "timeFrom", key = "DISC_F_FROM" }, { id = "timeTo", key = "DISC_F_TO" } }

---------------------------------------------------------------------------------------------------------------------
-- The table
---------------------------------------------------------------------------------------------------------------------
local function reqsToken(r) return r.reqs == true and "ok" or r.reqs == false and "err" or "text-3" end

-- "campaign Catalogue" for a guild that arrived on its own: the icon and the word, never the colour alone.
local function sourceText() return L["DISC_SEG_CATALOGUE"] end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, key and L[key] or ""
		return opts
	end
	local list = {
		col("emblem", nil, { width = View.EMBLEM + 12, sortable = false, text = function() return "" end }),
		col("name", "DISC_COL_NAME", { flex = 1.3, text = function(r) return r.name end, token = function() return "text-1" end }),
		col("faction", "DISC_COL_FACTION", { width = 84, text = function(r) return r.factionText end,
			token = function() return "text-2" end }),
		col("pace", "DISC_COL_PACE", { width = 96, text = function(r) return r.paceText end, value = function(r) return r.pace end,
			token = function() return "text-2" end }),
		col("acts", "DISC_COL_ACTS", { flex = 1.2, text = function(r) return r.acts end, token = function() return "text-2" end }),
		col("rec", "DISC_COL_REC", { width = 120, text = function(r) return r.recText end,
			value = function(r) return r.rec == 1 and 1 or r.rec == 2 and 2 or 3 end,
			token = function(r) return r.rec == 1 and "ok" or r.rec == 2 and "warn" or r.rec == 0 and "err" or "text-3" end }),   -- #395
		col("reqs", "DISC_COL_REQS", { width = 112, text = function(r) return r.reqsText end,
			value = function(r) return r.reqs == true and 1 or r.reqs == nil and 2 or 3 end, token = reqsToken,
			render = function(cell, r)
				local icon = r.reqs == true and "check" or r.reqs == false and "close" or nil
				local text = r.reqsText
				if icon then
					local red, green, blue = Theme.Color(reqsToken(r))
					text = ns.Assets.IconText(icon, 14, true, red, green, blue) .. " " .. text
				end
				cell:SetText(text)
				Theme.Text(cell, reqsToken(r))
			end }),
		col("found", "DISC_COL_FOUND", { width = 96, mono = true, text = function(r) return r.foundText end,
			value = function(r) return r.found end, token = function() return "text-2" end }),
		col("updated", "DISC_COL_UPDATED", { width = 104, text = function(r) return r.updatedText end,
			value = function(r) return -(r.updated or 0) end, token = function(r) return r.stale and "warn" or "text-2" end }),
		col("remove", nil, { width = View.COL_REMOVE, sortable = false, text = function() return "" end }),
	}
	if catalog() then
		table.insert(list, 3, col("source", "DISC_COL_SOURCE", { width = View.COL_SOURCE, tip = L["DISC_COL_SOURCE_TIP"],
			text = function(r) return r.cat and sourceText() or "" end, value = function(r) return r.cat and 1 or 2 end,
			token = function() return "text-2" end,
			render = function(cell, r)
				local text = ""
				if r.cat then
					local red, green, blue = Theme.Color("text-2")
					text = ns.Assets.IconText(View.ICONS.catalog, 14, true, red, green, blue) .. " " .. sourceText()
				end
				cell:SetText(text)
				Theme.Text(cell, "text-2")
			end }))
	end
	return list
end

local function rowSetup(row)
	row.emblem = ns.Emblem.Create(row, View.EMBLEM)
	row.remove = Widgets.Button(row, { text = L["DISC_REMOVE"], icon = ns.Assets.ActionIcon("DISC_REMOVE"), style = "text",
		height = Widgets.HEIGHT.small, onClick = function() if row.data then View:Remove(row.data.id) end end })
	Widgets.Tooltip.Attach(row.remove, function()
		return { L["DISC_REMOVE"], L[catalog() and "DISC_REMOVE_HIDE_TIP" or "DISC_REMOVE_TIP"] }
	end, "LEFT")
	Widgets.Tooltip.Attach(row, function(r)
		local d = r.data
		if not d then return nil end
		local lines = { d.name, { text = d.factionText .. (d.paceText ~= "" and (" · " .. d.paceText) or ""), token = "text-2" } }
		if d.cat then
			local red, green, blue = Theme.Color("text-2")
			lines[#lines + 1] = { text = ns.Assets.IconText(View.ICONS.catalog, 14, true, red, green, blue) .. " "
				.. L["DISC_CATALOGUE_TIP"], token = "text-2" }
		end
		if d.stale then lines[#lines + 1] = { text = L["DISC_STALE_TIP"], token = "warn" } end
		lines[#lines + 1] = { text = L["DISC_ROW_TIP"], token = "text-3" }
		return lines
	end, "LEFT")
end

local function rowUpdate(t, row, data)
	local pos = t.pos
	local first = pos and pos[1]
	row.emblem:ClearAllPoints()
	row.emblem:SetPoint("LEFT", row, "LEFT", (first and first.x or 0) + 4, 0)
	row.emblem:SetEmblem(data.emb, data.name, data.logo)
	local last = pos and pos[#pos]
	row.remove:ClearAllPoints()
	row.remove:SetPoint("RIGHT", row, "LEFT", last and (last.x + last.w - 4) or 0, 0)
	local armed = View.armed == data.id
	row.remove:SetLabel(armed and L["DISC_REMOVE_CONFIRM"] or L["DISC_REMOVE"])
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function place(f)
	local width = f:GetWidth() or 0
	if width <= 0 then width = 800 end
	local items = {}
	for _, c in ipairs(f.chips) do items[#items + 1] = c end
	for _, s in ipairs(f.selects) do items[#items + 1] = s end
	if f.reset:IsShown() then items[#items + 1] = f.reset end
	local top = 0
	if f.segment then   -- Find a guild: the segment has its own line above the filters
		f.segment:ClearAllPoints()
		f.segment:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		top = View.CHIP_HEIGHT + 8
	end
	local used = top + Widgets.Flow(f, items, width, View.CHIP_HEIGHT, 8, 0, top)
	f.count:ClearAllPoints()
	f.count:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(used + 8))
	f.count:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(used + 30))
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
end

function View:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	local state = self:Filters()
	for _, c in ipairs(f.chips) do c:SetSelected(state[c.id] == true) end
	for _, s in ipairs(f.selects) do
		local v
		if s.id == "timeFrom" or s.id == "timeTo" then v = state[s.id] or -1 else v = state[s.id] or 0 end
		s:Select(v, true)
	end
	local active = M().Count(state)
	f.reset:SetShown(active > 0)
	place(f)
	if f.segment then f.segment:Select(self.segment) end
	local rows, total, entries = self:Rows()
	self.rows, self.total = rows, total
	local empty = View.EmptyText(#rows, total, #entries)
	if empty then
		f.table:SetEmptyText(empty)
		if total == 0 then f.table.emptyButton:Hide() end
	end
	f.canReset = total > 0 and #rows == 0
	self.counted = View.CountText(#rows, total, entries, self.since)
	Widgets.Say(f.count, self.counted, "text-3")
	f.table:SetData(rows, true)
end

function View.build(f)
	View.frame = f
	if catalog() then
		f.segment = Widgets.Segmented(f, { { id = "all", text = L["DISC_SEG_ALL"] },
			{ id = "discovered", text = L["DISC_SEG_DISCOVERED"] }, { id = "catalog", text = L["DISC_SEG_CATALOGUE"] } },
			function(id) if id ~= View.segment then View:SetSegment(id) end end)
	end
	f.chips = {}
	for i, c in ipairs(View.CHIPS) do
		local chip = Widgets.Chip(f, { text = L[c.key], onClick = function() View:ToggleFilter(c.id) end,
			onResize = function() if View.frame then place(View.frame) end end })
		chip.id = c.id
		Widgets.Tooltip.Attach(chip, { L[c.key], L[c.key .. "_TIP"] }, "BOTTOM")
		f.chips[i] = chip
	end
	f.selects = {}
	for i, s in ipairs(View.SELECTS) do
		local find = s.id == "langs"   -- 29 languages: a list to search (#406)
		local sel = Widgets.Select(f, { width = View.SELECT_WIDTH, choices = View.Choices(s.id), filter = find,
			filterHint = find and L["GRPC_TYPE_TO_FILTER"] or nil, onSelect = function(v)
			if s.id == "timeFrom" or s.id == "timeTo" then View:SetFilter(s.id, v >= 0 and v or nil)
			else View:SetFilter(s.id, v) end
		end })
		sel.id = s.id
		Widgets.Tooltip.Attach(sel, { L[s.key], L["DISC_F_SELECT_TIP"] }, "BOTTOM")
		f.selects[i] = sel
	end
	f.reset = Widgets.Button(f, { text = L["DISC_F_RESET"], icon = ns.Assets.ActionIcon("DISC_F_RESET"), style = "text",
		dense = true, onClick = function() View:ResetFilters() end })
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 12, maxPool = 40,
		memory = "guilds.discovered", sort = { id = "updated" }, emptyIcon = "person_search", emptyText = L["DISC_LIST_EMPTY"],
		emptyAction = { text = L["DISC_F_RESET"], icon = ns.Assets.ActionIcon("DISC_F_RESET"), onClick = function() View:ResetFilters() end },
		onRowClick = function(data) if data and ns.DiscoverView then ns.DiscoverView:Open(data.id) end end,
		rowSetup = rowSetup,
		rowUpdate = function(row, data) rowUpdate(f.table, row, data) end,
		onRefresh = function(t) if not f.canReset then t.emptyButton:Hide() end end })
	f:SetScript("OnShow", function() View.armed = nil View:Look() View:Redraw() end)
	f:SetScript("OnHide", function() View:Leave() end)
	f:SetScript("OnSizeChanged", function() View:Redraw() end)
end

local def = { label = L["VIEW_DISCOVERED"], order = 71, dest = "guilds", guildless = true, visible = View.Visible,
	build = function(f)
		View.build(f)
		if f:IsVisible() then View:Look() end
		View:Redraw()
	end }
if ns.Shell then ns.Shell:RegisterView("discovered", def) end

-- The switches are known when the addon is enabled: with the realm catalogue the page is *Find a guild* (Q275).
if ns.OnEnable then
	ns.OnEnable(function()
		local on = catalog()
		def.label = L[on and "VIEW_FIND_GUILD" or "VIEW_DISCOVERED"]
		if ns.Shell then ns.Shell.PAGE_HELP.discovered = on and "PAGEHELP_FIND_GUILD" or "PAGEHELP_DISCOVERED" end
	end)
end

if ns.addon then
	ns.addon.DiscoveredView = View
	if ns.Bus then
		ns.Bus:On("DISCOVERED_CHANGED", function() View:Redraw() end)
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Redraw() end)
		ns.Bus:On("SETTINGS_CHANGED", function(key) if key == "logos" then View:Redraw() end end)   -- #401
	end
end
