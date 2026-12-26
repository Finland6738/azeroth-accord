-- Widget kit, part 3: DataTable, the table of docs/specs/ui-style.md §3 (M6.11) with the measures and roles of §9.6
-- (Material 3, M12.7: rows and header 32, header titles label medium in text-3, the hover a state layer of text-1 at 8 %,
-- the selected row secondary-container with radius 4): a header on surface-2 OUTSIDE the list,
-- sortable columns (the sorted one in accent-text with an arrow), fixed and flexible column widths, and rows recycled from a
-- pool (a fixed number of row frames that are re-filled while the list scrolls: the mouse wheel, the scroll bar in its
-- lane at the right, and Page Up / Page Down while the pointer is over the table). Lua 5.1; ordinary
-- frames. Blizzard's ScrollBox is not used: like Finland Dragon Credit Points (UI/Widgets/DataTable.lua, same owner,
-- GPL-3.0, ADR 0021) the table is its own pool, which behaves the same on every client and needs no fallback.
-- Budget (a 1000-member roster, SPEC-09): :SetData / :SortBy / scrolling touch at most `pool` rows and create no region;
-- a sort computes each row's key once and sorts an index list. The pool grows only when the window gets taller.
--
-- Sorting (docs/specs/ui-style.md §9.9, M13.8): every column that has a meaning to sort by is clickable, ascending first,
-- then descending, with the arrow. Rows without a sort key (nil or "") go last in both directions; ties keep the order
-- the caller gave. With opts.memory the choice is remembered per character (char.ui.tableSort[memory]).
--
-- columns: { { id, title (translated), width? (fixed, in points), flex? (share of the free width), grow? (a fixed column
--   that takes this share of the room left over, in a table with no flexible column), align? "LEFT" | "RIGHT" | "CENTER", sortable? (default true), mono? (numbers), text = function(data) -> string, token? = function(data) -> token,
--   tip? (translated: what the column means, in the header's tooltip), value? = function(data) -> sort key (default: the text), render? = function(cell, data, row) (custom cell),
--   person? (a column of player names: at least Widgets.NameWidth(), true by default for the ids of Widgets.PERSON_IDS;
--   false turns it off), minWidth? (a flexible column never narrower than this, in points: it takes its room before
--   the other flexible columns share the rest, #389; on a person column it replaces Widgets.NameWidth()) } }
-- opts: { rowHeight (32), headerHeight (32), pool (rows made, 40), maxPool (100), emptyText, onRowClick(data, row),
--   rowSetup(row) (a row is created), rowUpdate(row, data) (a row is filled),
--   rowTip(data) -> a tooltip content (#521: the lines of the row's own tooltip, e.g. who saw a bank log entry; the cells that
--   the client cut with dots follow as secondary lines) or nil,
--   member(data) -> a GUID or a name, or a list of them (review U-06: the members the row shows or names. A left click
--   opens the member card of the first that has one, unless onRowClick gives the row a meaning of its own; a right click
--   opens the row's menu), menu(data, row) -> Widgets.Menu items (the row's own actions, over the card, Whisper and
--   Invite in that menu),
--   sort = { id, desc } (the first order and its arrow), memory = "view.table" (the remembered sort),
--   level(data) -> 0, 1, 2... (M13.8: a row belongs to the row before it of a lower level: a sort orders the rows of one
--   level under their parent and keeps each with its own), prepare(sorted) (the rows in their order, before they are drawn), onSorted(id, desc) (after a
--   click on a header sorted the table), onWheel(delta) (the wheel goes to the caller, e.g. a sheet), noScrollbar (no
--   scroll bar, no lane kept for it and no Page keys),
--   isSelected(data) -> bool (M12.7: the selected rows; see :SetSelected),
--   onRefresh(table) (M16.4: after the rows on screen were filled, also after a scroll),
--   onSort(id) (M6.13: the CALLER sorts: a click on a header calls it instead of sorting, :SetData keeps the order it is
--   given and :SetSortMark paints the arrow; the Roster sorts its rows in its own model, grouped by account) }
-- Methods: :SetSource(count, at, keepOffset?) (M35.6: a list the table does not hold, for thousands of rows that the caller keeps packed:
--   count() rows, at(i) the data of row i, asked only for the rows on screen; the caller sorts, so opts.onSort; :SetData goes back to a
--   list), :SetData(list, keepOffset?), :SortBy(id, descending), :SetSortMark(id, descending), :Refresh(), :SetOffset(n), :VisibleRows(),
--   :OpenMember(data), :RowItems(data, row), :ShowRowMenu(row),
--   :GetData(), :GetSort(), :Click(id) (as a click on the header), :SetWindow(visible, skip) (a fixed number of rows from
--   the `skip`-th, for a table inside a scrolling sheet; a row's cells are also reached by column id, row.cells[id]), :SetEmptyText(text), :Capacity(), :Layout(),
--   :SetColumns(columns) (M6.13: another set of
--   columns, e.g. the Roster's column chooser; call :SetData or :Refresh after it),
--   :SetSelected(data | function(data) -> bool | nil), :IsSelected(data). A selected row shows its plain cells in
--   on-secondary-container; a cell with `render` keeps the colour the caller gives it, except the state colours and
--   text-3, which a selected row shows in on-secondary-container too (Theme.OnSelection, #495).
local ADDON_NAME, ns = ...
ns = ns or {}
local Widgets, Theme, Assets = ns.Widgets, ns.Theme, ns.Assets

local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local function textOf(col, data)
	local v = col.text and col.text(data)
	return v == nil and "" or tostring(v)
end

local function keyOf(col, data)
	local v
	if col.value then
		v = col.value(data)
	else
		v = textOf(col, data)
		-- a text that reads as a number sorts as one; "nan", "inf" (a player called Nan) stay texts (UI-12)
		local n = tonumber(v)
		if n and n == n and n ~= math.huge and n ~= -math.huge then v = n end
	end
	if v ~= v then return nil end   -- NaN from a value function: no value (it would break table.sort)
	if type(v) == "string" then
		if v == "" then return nil end
		return v:lower()
	end
	if type(v) == "boolean" then return v and 1 or 0 end
	return v
end

-- A stable order of `list` by value(item): numbers before texts, texts without case, items without a value (nil or "")
-- last in both directions, ties in the order given. Returns a new list (M13.8, also for the "Sort by" menus).
function Widgets.Sorted(list, value, descending)
	local col = { value = value }
	local order = {}
	for i, d in ipairs(list) do order[i] = { d = d, i = i, k = keyOf(col, d) } end
	table.sort(order, function(a, b)
		if a.k ~= b.k then
			if a.k == nil or b.k == nil then return b.k == nil end
			local ta, tb = type(a.k), type(b.k)
			local less
			if ta ~= tb then
				less = ta == "number"
			elseif ta == "string" then
				-- texts in the order of the game (SPEC-27 LANG-70): Hangul, Han and accented letters as the client sorts them
				local c = ns.Normalize.Collate(a.k, b.k)
				if c == 0 then return a.i < b.i end
				less = c < 0
			else
				less = a.k < b.k
			end
			if descending then return not less end
			return less
		end
		return a.i < b.i
	end)
	local out = {}
	for i, o in ipairs(order) do out[i] = o.d end
	return out
end

-- The remembered sorts (docs/specs/ui-style.md §9.9): char.ui.tableSort[key] = { id, desc }, per view and character.
local Memory = {}
Widgets.SortMemory = Memory
function Memory.Get(key)
	local all = ns.Config and ns.Config:Get("char.ui.tableSort")
	local v = type(all) == "table" and key and all[key]
	if type(v) == "table" and type(v.id) == "string" then return v.id, v.desc == true end
	return nil
end
function Memory.Set(key, id, descending)
	if not (ns.Config and key) then return false end
	local all = {}
	for k, v in pairs(ns.Config:Get("char.ui.tableSort") or {}) do all[k] = v end
	all[key] = { id = id, desc = descending and true or false }
	return ns.Config:Set("char.ui.tableSort", all)
end

-- Sorts nested rows (opts.level): the rows of the lowest level of `list` are ordered, each followed by what was under it,
-- sorted the same way.
local function sortTree(list, col, descending, level)
	local value = function(d) return keyOf(col, d) end
	if not level then return Widgets.Sorted(list, value, descending) end
	if #list == 0 then return {} end
	local top = level(list[1])
	for _, d in ipairs(list) do top = min(top, level(d)) end
	local blocks, current = {}, nil
	for _, d in ipairs(list) do
		if current and level(d) > top then
			current.children[#current.children + 1] = d
		else
			current = { head = d, children = {} }
			blocks[#blocks + 1] = current
		end
	end
	local out = {}
	for _, b in ipairs(Widgets.Sorted(blocks, function(b) return value(b.head) end, descending)) do
		out[#out + 1] = b.head
		for _, d in ipairs(sortTree(b.children, col, descending, level)) do out[#out + 1] = d end
	end
	return out
end

-- A column of player names is at least as wide as an icon, two spaces and 30 characters of the body font (owner,
-- 2026-12-01). The ids that are such a column unless they say `person = false`:
Widgets.PERSON_IDS = { name = true, who = true, author = true, by = true, from = true, player = true, member = true,
	requester = true, mentor = true, crafter = true, buyer = true, seller = true, leader = true, holder = true,
	newcomer = true, bidder = true, winner = true }
Widgets.NAME_CHARS, Widgets.NAME_ICON = 30, 16
local nameWidth
function Widgets.NameWidth()
	if nameWidth then return nameWidth end
	local w
	local probe = UIParent and UIParent.CreateFontString and Theme.NewText(UIParent, "Body", "text-1") or nil
	if probe then
		probe:SetText(("Abcdefghij"):rep(Widgets.NAME_CHARS / 10))
		local text = probe:GetStringWidth() or 0
		probe:SetText("  ")
		local gap = probe:GetStringWidth() or 0
		probe:Hide()
		if text > 0 then w = Widgets.NAME_ICON + gap + text end
	end
	nameWidth = math.ceil(w or (Widgets.NAME_ICON + 8 + Widgets.NAME_CHARS * 7)) + 8   -- 8: the cell's own padding
	return nameWidth
end
local function isPerson(c)
	if c.person ~= nil then return c.person == true end
	return Widgets.PERSON_IDS[c.id] == true
end

-- The lane at the right of the rows where the scroll bar is (#388, #386, #460): always kept (a table that starts to
-- scroll does not move its columns), so a button, a number or a text of the last column never goes under it. The bar
-- answers on the whole lane and draws Widgets.SCROLL_WIDTH in its middle.
Widgets.TABLE_LANE = 12

-- The empty state of a table with `emptyIcon`: the sizes, and the lowest list that shows the picture and the button.
Widgets.EMPTY = { icon = 32, top = 24, gap = 12, tall = 120 }

-- An empty page whose rows come from guildmates says whose are counted (review U-04): the member who is the only one
-- with the addon must not read it as broken. "N online now" are the other guildmates with Accord.
function Widgets.CountedOnly(text)
	local n = ns.Sync and ns.Sync:Status().peers or 0
	return ns.Locales.Sentences(text, ns.L["ADDON_ONLY_COUNTED"]:format(n))
end

function Widgets.DataTable(parent, columns, opts)
	opts = opts or {}
	local rowH, headH = opts.rowHeight or 32, opts.headerHeight or 32
	local t = CreateFrame("Frame", nil, parent)
	t.columns, t.data, t.sorted, t.rows = columns, {}, {}, {}
	t.offset, t.rowH, t.headH = 0, rowH, headH
	t.sortId, t.sortDesc = nil, false
	local selected = opts.isSelected
	local source   -- { count, at } of :SetSource, nil for the list in t.sorted
	local function total() if source then return source.count() end return #t.sorted end
	local function rowAt(i) if source then return source.at(i) end return t.sorted[i] end
	local lane = opts.noScrollbar and 0 or Widgets.TABLE_LANE
	t.lane = lane

	if t.SetClipsChildren then t:SetClipsChildren(true) end   -- a header or a cell never shows outside the table
	t.head = CreateFrame("Frame", nil, t)
	t.head:SetHeight(headH)
	t.head:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
	t.head:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
	t.head.fill = Theme.Slice(t.head, "rr_fill_8", "surface-2", "BACKGROUND")
	t.head.fill:SetAllPoints(t.head)
	t.list = CreateFrame("Frame", nil, t)
	t.list:SetPoint("TOPLEFT", t.head, "BOTTOMLEFT", 0, -2)
	t.list:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
	t.list:EnableMouseWheel(true)
	t.empty = Theme.NewText(t.list, "Body", "text-3")
	t.empty:SetJustifyH("LEFT")
	t.empty:SetPoint("TOPLEFT", t.list, "TOPLEFT", 12, -12)
	t.empty:SetPoint("TOPRIGHT", t.list, "TOPRIGHT", -12, -12)   -- a long message wraps
	t.empty:SetText(opts.emptyText or "")
	-- an empty page that helps (usability pass, 2026-11-30): the module's picture over the sentence, both in the middle,
	-- and the button of the next step. A table too low for them keeps the sentence alone, as before.
	if opts.emptyIcon then
		t.emptyIcon = Widgets.Icon(t.list, opts.emptyIcon, Widgets.EMPTY.icon, "text-3")
		t.emptyIcon:SetPoint("TOP", t.list, "TOP", 0, -Widgets.EMPTY.top)
		t.emptyIcon:Hide()
	end
	if opts.emptyAction then
		local a = opts.emptyAction
		t.emptyButton = Widgets.Button(t.list, { text = a.text, icon = a.icon, style = "tonal", dense = true, onClick = a.onClick })
		t.emptyButton:SetPoint("TOP", t.empty, "BOTTOM", 0, -Widgets.EMPTY.gap)
		t.emptyButton:Hide()
	end
	local function paintEmpty(shown)
		t.empty:SetShown(shown)
		local said = shown and (t.empty:GetText() or "") ~= ""
		local height = t.list:GetHeight() or 0
		local tall = height <= 0 or height >= Widgets.EMPTY.tall   -- 0: not laid out yet
		local picture = said and tall and t.emptyIcon ~= nil
		if t.emptyIcon then t.emptyIcon:SetShown(picture) end
		if t.emptyButton then t.emptyButton:SetShown(said and tall) end
		local y = picture and (Widgets.EMPTY.top + Widgets.EMPTY.icon + Widgets.EMPTY.gap) or Widgets.EMPTY.gap
		t.empty:ClearAllPoints()
		t.empty:SetPoint("TOPLEFT", t.list, "TOPLEFT", Widgets.EMPTY.gap, -y)
		t.empty:SetPoint("TOPRIGHT", t.list, "TOPRIGHT", -Widgets.EMPTY.gap, -y)
		t.empty:SetJustifyH(picture and "CENTER" or "LEFT")
	end

	-- the scroll bar of the kit in the lane at the right edge (#460): the thumb is dragged, a click on the track pages;
	-- the rows, and so their buttons, end where the lane starts
	t.scroll = Widgets.ScrollBar(t.list, function() return total(), t:Capacity(), t.offset end,
		function(offset) t:SetOffset(offset) end, { hit = Widgets.TABLE_LANE, page = true })
	t.scroll:SetPoint("TOPRIGHT", t.list, "TOPRIGHT", 0, -2)
	t.scroll:Hide()

	-- Page Up / Page Down while the pointer is over the table (a table has no keyboard focus of its own). The keyboard is
	-- taken only then, only while the bar shows (`keys` is its child) and never in combat: the game guards
	-- SetPropagateKeyboardInput there. Every other key goes on to the game.
	if not opts.noScrollbar then
		local keys = CreateFrame("Frame", nil, t.scroll)
		t.keys = keys
		local listening = false
		local function listen(want)
			if want == listening then return end
			listening = want
			if keys.EnableKeyboard then keys:EnableKeyboard(want) end
		end
		local function fighting() return InCombatLockdown ~= nil and InCombatLockdown() and true or false end
		keys:SetScript("OnUpdate", function()
			listen(not fighting() and t.IsMouseOver ~= nil and t:IsMouseOver() and true or false)
		end)
		keys:SetScript("OnHide", function() listen(false) end)
		keys:SetScript("OnKeyDown", function(self, key)
			if fighting() then listen(false) return end
			local page = key == "PAGEUP" and -1 or key == "PAGEDOWN" and 1 or nil
			local mine = page ~= nil and t:IsMouseOver() and true or false
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not mine) end
			if mine then t:SetOffset(t.offset + page * t:Capacity()) end
		end)
		if keys.EnableKeyboard then keys:EnableKeyboard(false) end   -- a key script alone must not take the keyboard
	end

	-- the column positions: the fixed ones keep their width, the flexible ones share what is left. When the fixed widths do
	-- not fit (a narrow window, many columns: found in game, 2026-11-26), every fixed column shrinks by the same share,
	-- down to MIN_SHRINK of its width, each flexible one keeps FLEX_MIN, and the texts are cut with dots; what still does
	-- not fit is clipped at the table's edge (never drawn outside the window).
	local FLEX_MIN, MIN_SHRINK = 60, 0.45
	-- the least width of a flexible column: its minWidth, else NameWidth() for a person column, else none (FLEX_MIN)
	local function floorOf(c, NAME)
		if c.minWidth then return max(c.minWidth, FLEX_MIN) end
		if isPerson(c) then return NAME end
		return nil
	end
	local function widths()
		local total = ((t:GetWidth() or 0) > 50 and t:GetWidth() or 800) - lane
		local NAME = Widgets.NameWidth()
		local fixed, flex, flexCount, grow, held = 0, 0, 0, 0, 0
		for _, c in ipairs(columns) do
			if c.width and isPerson(c) then
				held = held + max(c.width, NAME)   -- a fixed name column never shrinks under NAME
				grow = grow + (c.grow or 0)
			elseif c.width then
				fixed = fixed + c.width
				grow = grow + (c.grow or 0)
			else
				flex = flex + (c.flex or 1)
				flexCount = flexCount + 1
				local least = floorOf(c, NAME)
				if least then held = held + least - FLEX_MIN end   -- the fixed ones shrink first to make room for it
			end
		end
		local avail = max(total - 16 - held, 0)
		local k = 1
		if fixed > 0 and fixed + flexCount * FLEX_MIN > avail then
			k = max(MIN_SHRINK, (avail - flexCount * FLEX_MIN) / fixed)
		end
		for _, c in ipairs(columns) do
			local least = not c.width and floorOf(c, NAME)
			if least then avail = avail + least - FLEX_MIN end   -- given back to the flexible pool
		end
		local free = max(avail - floor(fixed * k), flexCount * FLEX_MIN)
		-- a flexible column whose share is under its least width (a name: NAME; a minWidth) takes that width; the others
		-- share what is left
		local pinned, pool = {}, flex
		for _ = 1, #columns do
			local changed = false
			for i, c in ipairs(columns) do
				local least = not c.width and floorOf(c, NAME)
				if least and not pinned[i] and pool > 0 and free * (c.flex or 1) / pool < least then
					pinned[i], free, pool, changed = least, max(free - least, 0), pool - (c.flex or 1), true
				end
			end
			if not changed then break end
		end
		local spare = (flexCount == 0 and grow > 0) and max(avail - fixed, 0) or 0
		local out, x = {}, 8
		for i, c in ipairs(columns) do
			local w
			if c.width and isPerson(c) then
				w = max(c.width, NAME) + (spare > 0 and floor(spare * (c.grow or 0) / grow) or 0)
			elseif c.width then
				w = floor(c.width * k) + (spare > 0 and floor(spare * (c.grow or 0) / grow) or 0)
			elseif pinned[i] then
				w = pinned[i]
			else
				w = pool > 0 and max(FLEX_MIN, floor(free * (c.flex or 1) / pool)) or FLEX_MIN
			end
			out[i] = { x = x, w = w }
			x = x + w
		end
		t.shrink = k
		return out
	end

	local function place(fs, frame, col, pos)
		fs:ClearAllPoints()
		fs:SetWidth(max(pos.w - 8, 1))
		fs:SetJustifyH(col.align or "LEFT")
		fs:SetPoint("LEFT", frame, "LEFT", pos.x, 0)
	end

	-- header: a button per column; the label sits where the cells' text sits, the arrow of the sorted column next to it
	t.heads = {}
	local function makeHead(i)
		local b = CreateFrame("Button", nil, t.head)
		b:SetHeight(headH)
		b.label = Theme.NewText(b, "label-medium", "text-3")
		-- one line inside the column, cut with dots; the whole title in a tooltip when cut (UI-11, LANG-60)
		if b.label.SetWordWrap then b.label:SetWordWrap(false) end
		if b.label.SetMaxLines then b.label:SetMaxLines(1) end
		b.label.tipsWhenCut = true
		if Widgets.Tooltip then
			Widgets.Tooltip.Attach(b, function(self)
				local fs = self.label
				local col = self.col
				if col and col.tip then return { col.title or "", col.tip } end
				if col and fs.IsTruncated and fs:IsTruncated() then return { col.title or "" } end
				return nil
			end, "TOP")
		end
		b.arrow = b:CreateTexture(nil, "OVERLAY")
		b.arrow:SetTexture(Assets.textures.icons.path)
		b.arrow:SetSize(12, 12)
		Theme.Tint(b.arrow, "accent-text")
		b.arrow:Hide()
		b.index = i
		t.heads[i] = b
		return b
	end
	local function setHead(b, c)
		b.col = c
		-- a column that says sortable = false has no click at all
		b:SetScript("OnClick", c.sortable ~= false and function() t:Click(c.id) end or nil)
		-- `headIcon`: an icon in place of the title, which stays the first line of the tooltip
		b.label:SetText(c.headIcon and "" or ns.Normalize.Upper(c.title or ""))   -- accents and Cyrillic too (L10N-03)
		if c.headIcon then
			b.icon = b.icon or Widgets.Icon(b, c.headIcon, 16, "text-3", "OVERLAY")
			Assets.SetIcon(b.icon, c.headIcon)
		end
		if b.icon then b.icon:SetShown(c.headIcon ~= nil) end
		b:Show()
	end
	for i, c in ipairs(columns) do setHead(makeHead(i), c) end

	local function placeHead(b, col, pos)
		b:ClearAllPoints()
		b:SetPoint("LEFT", t.head, "LEFT", pos.x, 0)
		b:SetWidth(max(pos.w - 4, 1))
		b.label:ClearAllPoints()
		b.arrow:ClearAllPoints()
		-- the title never runs into the next column: its width is the column's, less the arrow's room (UI-11)
		local room = max(pos.w - 4 - 15, 1)
		b.label:SetWidth(0)   -- unbounded while it is measured
		b.label:SetWidth(min(room, (b.label:GetStringWidth() or 0) + 1))
		local align = col.align or "LEFT"
		if col.headIcon then   -- at the left, over the cells' pictures, the arrow after it
			b.icon:ClearAllPoints()
			b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
			b.arrow:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
		elseif align == "RIGHT" then
			b.label:SetPoint("RIGHT", b, "RIGHT", -4, 0)
			b.arrow:SetPoint("RIGHT", b.label, "LEFT", -3, 0)
		elseif align == "CENTER" then
			b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
			b.arrow:SetPoint("LEFT", b.label, "RIGHT", 3, 0)
		else
			b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
			b.arrow:SetPoint("LEFT", b.label, "RIGHT", 3, 0)
		end
	end

	function t:Layout()
		local pos = widths()
		self.pos = pos
		for i, b in ipairs(self.heads) do if columns[i] then placeHead(b, columns[i], pos[i]) end end
		for _, r in ipairs(self.rows) do
			for i, fs in ipairs(r.cells) do if columns[i] then place(fs, r, columns[i], pos[i]) end end
		end
	end

	-- the cells a row needs for the current columns (created once, re-fonted when a column is mono or not; extra cells hide)
	function t.ensureCells(r)
		for key in pairs(r.cells) do
			if type(key) == "string" then r.cells[key] = nil end
		end
		for ci, c in ipairs(columns) do
			local fs = r.cells[ci]
			if not fs then
				fs = Theme.NewText(r, c.mono and "Mono" or "Body", "text-1")
				-- one line: a long text (a Forever full name "Name Surname-Realm") is cut with dots, never wrapped; the
				-- row's tooltip shows it whole (SPEC-11 §6.6)
				if fs.SetWordWrap then fs:SetWordWrap(false) end
				if fs.SetMaxLines then fs:SetMaxLines(1) end
				fs.tipsWhenCut = true   -- the row's tooltip carries the whole text (the width check of Tests/test_locales.lua)
				r.cells[ci] = fs
			else
				fs:SetFontObject(Theme.Font(c.mono and "Mono" or "Body"))
				fs:Show()
			end
			r.cells[c.id] = r.cells[ci]   -- also by the column's id
		end
		for ci = #columns + 1, #r.cells do r.cells[ci]:Hide() end
	end

	-- The whole texts of the cells of row `r` that the client cut with dots (FontString:IsTruncated), for its tooltip.
	function t.CutTexts(r)
		local out = {}
		for ci, c in ipairs(columns) do
			local fs = r.cells[ci]
			if fs and not c.render and fs.IsTruncated and fs:IsTruncated() and r.data then out[#out + 1] = textOf(c, r.data) end
		end
		return out
	end

	local function newRow(i)
		local r = CreateFrame("Button", nil, t.list)
		r:SetHeight(rowH)
		r:SetPoint("TOPLEFT", t.list, "TOPLEFT", 0, -(i - 1) * rowH)
		r:SetPoint("TOPRIGHT", t.list, "TOPRIGHT", -lane, -(i - 1) * rowH)   -- the lane of the scroll bar stays free
		-- the selected row: the tonal fill under everything else of the row
		r.selection = Theme.Slice(r, "rr_fill_4", "secondary-container", "BACKGROUND")
		r.selection:SetDrawLayer("BACKGROUND", -1)
		r.selection:SetAllPoints(r)
		r.selection:Hide()
		-- the hover: a state layer of text-1 at 8 % (docs/specs/ui-style.md §9.6, M12.6), at once (no fade on 40 rows)
		r.hover = Widgets.StateLayer(r, "text-1", { layer = "BACKGROUND", fade = false })
		r.line = Widgets.Divider(r, "BORDER")
		r.line:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.line:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
		r.cells = {}
		t.ensureCells(r)
		r:SetScript("OnEnter", function(self)
			Widgets.SetState(self.hover, "hover")
			local cut = t.CutTexts(self)
			local own = opts.rowTip and self.data and opts.rowTip(self.data) or nil
			if own and Widgets.Tooltip then
				for _, text in ipairs(cut) do own[#own + 1] = { text = text, token = "text-3" } end
				Widgets.Tooltip.Show(self, own)
				self.cutTip = true
			elseif #cut > 0 and Widgets.Tooltip then
				cut.title = false   -- the whole texts, all alike: none of them is a title (#391)
				Widgets.Tooltip.Show(self, cut)
				self.cutTip = true
			end
		end)
		r:SetScript("OnLeave", function(self)
			Widgets.SetState(self.hover, nil)
			if self.cutTip and Widgets.Tooltip then Widgets.Tooltip.Hide() end
			self.cutTip = nil
		end)
		if opts.member or opts.menu then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
		r:SetScript("OnClick", function(self, button)
			if not self.data then return end
			if button == "RightButton" then
				if opts.member or opts.menu then t:ShowRowMenu(self) end
			elseif opts.onRowClick then
				opts.onRowClick(self.data, self)
			elseif opts.member then
				t:OpenMember(self.data)
			end
		end)
		-- the positions may belong to the old set of columns: SetColumns asks the width, and the client can fire
		-- OnSizeChanged (and grow the pool) before Layout has the new positions; Layout places these cells then
		if t.pos then
			for ci, fs in ipairs(r.cells) do if columns[ci] and t.pos[ci] then place(fs, r, columns[ci], t.pos[ci]) end end
		end
		if opts.rowSetup then opts.rowSetup(r) end
		r:Hide()
		return r
	end
	for i = 1, opts.pool or 40 do t.rows[i] = newRow(i) end

	-- The click rule of the rows (review U-06)
	local function refsOf(data)
		local m = opts.member and opts.member(data)
		if type(m) == "table" then return m end
		return { m }
	end

	function t:OpenMember(data)
		local Card = ns.MemberCard
		if not (Card and data) then return false end
		for _, ref in ipairs(refsOf(data)) do
			if Card:Open(ref) then return true end
		end
		return false
	end

	-- The items of a row's menu: its own actions, then the members' (a header with the name when none was given).
	function t:RowItems(data, row)
		local items = {}
		for _, it in ipairs(opts.menu and opts.menu(data, row) or {}) do items[#items + 1] = it end
		if ns.MemberCard then
			local own, name = ns.MemberCard.MenuItems(refsOf(data))
			for _, it in ipairs(own) do items[#items + 1] = it end
			if name and items[1] and not items[1].header then table.insert(items, 1, { text = name, header = true }) end
		end
		return items
	end

	function t:ShowRowMenu(row)
		local data = row and row.data
		if not data then return false end
		local items = self:RowItems(data, row)
		if #items == 0 then return false end
		if Widgets.Tooltip then Widgets.Tooltip.Hide() end
		Widgets.Menu.Show(row, items, 240)
		return true
	end

	-- The pool grows only when the table gets taller than its rows (a resize, never while it is filled).
	local function grow()
		local h = t.list:GetHeight() or 0
		local want = min(ceil(h / rowH), opts.maxPool or 100)
		for i = #t.rows + 1, want do t.rows[i] = newRow(i) end
	end

	function t:Capacity()
		if self.window then return min(#self.rows, self.window) end
		local h = self.list:GetHeight() or 0
		if h < rowH then h = rowH * 14 end
		return min(#self.rows, max(floor(h / rowH), 1))
	end

	-- the sorted column's title in accent-text with the arrow, the others text-3 without
	local function paintSort(id, descending)
		for i, b in ipairs(t.heads) do
			local active = columns[i] ~= nil and columns[i].id == id
			Theme.Text(b.label, active and "accent-text" or "text-3")
			if b.icon then Theme.Tint(b.icon, active and "accent-text" or "text-3") end
			b.arrow:SetShown(active)
			if active then b.arrow:SetTexCoord(Assets.IconCoords(descending and "arrow_down" or "arrow_up")) end
		end
	end

	-- Paints the sort arrow without sorting (the caller sorts, opts.onSort). Returns false for an unknown column.
	function t:SetSortMark(id, descending)
		for _, c in ipairs(columns) do
			if c.id == id then
				self.sortId, self.sortDesc = id, descending and true or false
				paintSort(id, self.sortDesc)
				return true
			end
		end
		self.sortId, self.sortDesc = nil, false
		paintSort(nil, false)
		return false
	end

	local function columnOf(id)
		for _, c in ipairs(columns) do if c.id == id then return c end end
		return nil
	end

	function t:SortBy(id, descending)
		local col = columnOf(id)
		if not col then return false end
		if descending == nil then descending = (self.sortId == id) and not self.sortDesc or false end
		self.sortId, self.sortDesc = id, descending
		source = nil
		if opts.onSort then
			paintSort(id, descending)
			return true
		end
		self.sorted = sortTree(self.data, col, descending, opts.level)
		if opts.prepare then opts.prepare(self.sorted) end
		paintSort(id, descending)
		self.offset = 0
		self:Refresh()
		return true
	end

	-- A click on the header of `id`: the caller sorts (opts.onSort), or the table does and remembers it.
	function t:Click(id)
		local col = columnOf(id)
		if not col or col.sortable == false then return false end
		if opts.onSort then opts.onSort(id) return true end
		self:SortBy(id)
		if opts.memory then Memory.Set(opts.memory, self.sortId, self.sortDesc) end
		if opts.onSorted then opts.onSorted(self.sortId, self.sortDesc) end
		return true
	end

	-- The remembered sort, else the first one, once the columns have it.
	local function restore()
		local id, desc = Memory.Get(opts.memory)
		local col = id and columnOf(id)
		if not (col and col.sortable ~= false) and opts.sort then id, desc = opts.sort.id, opts.sort.desc end
		if id and columnOf(id) then t:SetSortMark(id, desc) end
	end

	-- Exactly `visible` rows from the `skip`-th (a table inside a scrolling sheet, which gives it that height).
	function t:SetWindow(visible, skip)
		self.window = visible
		for i = #self.rows + 1, visible do self.rows[i] = newRow(i) end
		self:SetOffset(skip or 0)
	end

	-- Another set of columns (the cells and the header buttons are reused, the extra ones hide).
	function t:SetColumns(cols)
		columns = cols or {}
		self.columns = columns
		for i, c in ipairs(columns) do setHead(self.heads[i] or makeHead(i), c) end
		for i = #columns + 1, #self.heads do self.heads[i]:Hide() end
		for _, r in ipairs(self.rows) do t.ensureCells(r) end
		self.pos = nil   -- the old positions do not fit the new columns (Layout makes them again)
		if self.sortId and not self:SetSortMark(self.sortId, self.sortDesc) then self.sortId = nil end
		if not self.sortId and not opts.onSort then restore() end
		self:Layout()
	end

	-- Other heights of the rows and of the header (a page's low layout).
	function t:SetMetrics(rowHeight, headerHeight)
		if rowHeight == rowH and headerHeight == headH then return end
		rowH, headH = rowHeight, headerHeight
		self.rowH, self.headH = rowH, headH
		self.head:SetHeight(headH)
		for _, b in ipairs(self.heads) do b:SetHeight(headH) end
		for i, r in ipairs(self.rows) do
			r:SetHeight(rowH)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -(i - 1) * rowH)
			r:SetPoint("TOPRIGHT", self.list, "TOPRIGHT", -lane, -(i - 1) * rowH)
		end
		self:Refresh()
	end

	function t:GetSort() return self.sortId, self.sortDesc end
	function t:GetData() return self.sorted end

	function t:SetData(list, keepOffset)
		source = nil
		self.data = list or {}
		local offset = self.offset
		if self.sortId and not opts.onSort then
			self:SortBy(self.sortId, self.sortDesc)
			if keepOffset then self:SetOffset(offset) end
		else
			self.sorted = {}
			for i, d in ipairs(self.data) do self.sorted[i] = d end
			if opts.prepare then opts.prepare(self.sorted) end
			if not (opts.onSort or keepOffset) then self.offset = 0 end   -- a caller that sorts keeps the place in its list (Refresh clamps it)
			self:Refresh()
		end
	end

	function t:SetSource(count, at, keepOffset)
		source = { count = count, at = at }
		self.data, self.sorted = {}, {}
		if not keepOffset then self.offset = 0 end
		self:Refresh()
	end

	function t:SetOffset(n)
		local top = max(total() - self:Capacity(), 0)
		self.offset = min(max(n, 0), top)
		self:Refresh()
	end

	local function paintScroll(n, cap)
		if n <= cap or opts.noScrollbar then t.scroll:Hide(); return end
		local h = (t.list:GetHeight() or 0) - 4
		if h <= 0 then h = cap * rowH end
		t.scroll:Paint(h)
	end

	function t:Refresh()
		if not self.pos then self:Layout() end
		local cap, n = self:Capacity(), total()
		self.offset = min(self.offset, max(n - cap, 0))
		for i, r in ipairs(self.rows) do
			local data = i <= cap and self.offset + i <= n and rowAt(self.offset + i) or nil
			r.data = data
			if data then
				local on = self:IsSelected(data)
				r.selection:SetShown(on)
				Widgets.SetStateColor(r.hover, on and "on-secondary-container" or "text-1")
				for ci, c in ipairs(columns) do
					local fs = r.cells[ci]
					if c.render then
						c.render(fs, data, r)
					else
						fs:SetText(textOf(c, data))
						Theme.Text(fs, on and "on-secondary-container" or c.token and c.token(data) or "text-1")
					end
				end
				if opts.rowUpdate then opts.rowUpdate(r, data) end
				-- status and muted texts of a selected row, whoever wrote them (#495); only rows that are or were selected
				if on or r.onSelection then
					Theme.OnSelection(r, on)
					r.onSelection = on or nil
				end
				r:Show()
			else
				r:Hide()
			end
		end
		paintEmpty(n == 0)
		paintScroll(n, cap)
		if opts.onRefresh then opts.onRefresh(self) end
	end

	function t:VisibleRows()
		local out = {}
		for _, r in ipairs(self.rows) do if r:IsShown() then out[#out + 1] = r end end
		return out
	end

	function t:SetEmptyText(text)
		self.empty:SetText(text or "")
		if self.sorted and total() == 0 then paintEmpty(true) end
	end

	-- Which rows are selected: a record (compared as a value), a function of the record, or nil for none.
	function t:SetSelected(value)
		selected = value
		self:Refresh()
	end
	function t:IsSelected(data)
		if type(selected) == "function" then return selected(data) and true or false end
		return selected ~= nil and data == selected
	end

	t.list:SetScript("OnMouseWheel", function(_, delta)
		if opts.onWheel then opts.onWheel(delta) else t:SetOffset(t.offset - delta * 3) end
	end)
	t:SetScript("OnSizeChanged", function() grow(); t:Layout(); t:Refresh() end)
	if not opts.onSort then restore() end
	t:Layout()
	return t
end
