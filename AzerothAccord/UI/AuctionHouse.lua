-- AuctionHouseView (UI/AuctionHouse.lua): the "Auction house" page of the Economy destination (M35.6; SPEC-32 §11, ui-style §9.9,
-- ADR 0055, requirements AH-01, AH-06, AH-13, AH-14). Lua 5.1.
--
-- Three chips choose the house, each with the age of its newest scan; a line says whose list is shown, with a menu for the other one
-- and for hiding an author; when the guild has a newer scan, one button gets it (nothing is fetched by opening the page). The table is
-- the client's Browse list: price, name, level, available, every column sorts. About 16 row frames are re-used, whatever the number of
-- items; the scan and the order of its rows are kept packed (UI/AuctionHouseModel.lua), read and sorted in slices of the Executor, and
-- let go when the page closes. The page only reads: it never bids, buys, posts, cancels or writes the game's favourites (AH-01).
--
--   View:Open() -> the panel shows the page        View:SelectHouse(house), View:SelectSource("mine" | "guild")
--   View:SortBy(key)                               as a click on a header: "price", "name", "level", "available"
--   View:Get()                                     the button "Get it": AH.Lane:Get
--   View:Release()                                 lets the scan go (the page closed)
--   View.ChipText(house), View.ChipTip(house), View.SourceText(), View.MenuItems(), View.FootText()      plain texts, tested offline
-- Switch `auctionhouse` off: the page is not registered and no event is listened to.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.AuctionHouseView, ns.modules = View, ns.modules or {}
ns.modules.AuctionHouseView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local Model = ns.AuctionHouseModel
local ipairs, tostring, max = ipairs, tostring, math.max
local concat, sort = table.concat, table.sort

View.ROW_HEIGHT = 32
View.ICON = 16
View.POOL = 16
View.SORT_MEMORY = "economy.auctionhouse"
View.REQUEST_EVERY = 0.25     -- seconds between two rounds of names asked for, while the list is sorted by name
View.REQUESTS = 40            -- names asked for in a round
View.LOOKS = 200              -- rows looked at in a round
View.RESORT_EVERY = 10        -- seconds between two sorts by name while the names arrive
View.LAST_WAIT = 3            -- seconds without a new name before the last sort
View.REDRAW_DELAY = 0.2
View.ASKED_MAX = 200          -- names asked for by the rows on screen that are remembered
View.CACHE = 8                -- orders kept while the page is open: 40 KB each at the cap

local HOUSE_KEY = { alliance = "RECRUIT_ALLIANCE", neutral = "AHP_NEUTRAL", horde = "RECRUIT_HORDE" }
local FAILED = { damaged = true, nobody = true, incomplete = true, stopped = true, failed = true, old = true }

-- What the open page holds; everything that weighs is dropped by View:Release.
local state = { pick = {}, cache = {}, asked = {}, askedCount = 0, gen = 0 }
View.state = state

local function AH() return ns.AH end
local function now() return ns.Compat.ServerTime() end
local function age(at) return ns.Dates.Age(max(0, now() - at)) end
local function on() return AH() ~= nil and AH().Enabled() end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end

-- "Alice" of "Alice-Realm"; "A guildmate" when the name is not known.
local function who(name)
	local short = name and ns.Compat.SplitName(name)
	return short and escape(short) or L["AHP_SOMEONE"]
end

local function shown() return View.frame ~= nil and View.frame:IsVisible() and true or false end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.HouseName(house) return L[HOUSE_KEY[house]] end

function View.ChipText(house)
	local at = Model.Newest(house)
	return View.HouseName(house) .. " · " .. (at and age(at) or "—")
end

function View.ChipTip(house)
	local at, scan, src, claim = Model.Newest(house)
	local out = { View.HouseName(house) }
	if not at then
		out[2] = L["AHP_NO_SCAN"]
	elseif claim and at == claim.at and (not scan or claim.at > scan.at) then
		out[2] = claim.own and L["AHP_MENU_MINE"]:format(age(claim.at)) or L["AHP_MENU_BOARD"]:format(who(claim.name), age(claim.at))
	elseif src == "mine" then
		out[2] = L["AHP_MENU_MINE"]:format(age(scan.at))
	else
		out[2] = L["AHP_MENU_BOARD"]:format(who(scan.who), age(scan.at))
	end
	return out
end

-- The line under the chips: whose list is shown, how old, how many items.
function View.SourceText()
	local scan, src = state.scan, state.src
	if not scan then return "" end
	local text = src == "mine" and L["AHP_SRC_MINE"]:format(age(scan.at), scan.n)
		or L["AHP_SRC_BOARD"]:format(who(scan.who), age(scan.at), scan.n)
	local parts = { text }
	if src == "mine" and (scan.left or 0) > 0 then parts[#parts + 1] = L["AHP_LEFT_OUT"]:format(scan.left) end
	if now() - scan.at > Model.OLD * AH().DAY then parts[#parts + 1] = L["AHP_OLD"] end
	return concat(parts, " · ")
end

-- The footer: the count and what is being done.
function View.FootText()
	local parts = {}
	if state.sheet then parts[#parts + 1] = L["AHP_COUNT"]:format(state.sheet.n) end
	if state.busy then
		parts[#parts + 1] = state.sheet and L["AHP_SORTING"] or L["AHP_READING"]
	end
	local naming = state.naming
	if naming and naming.left > 0 then parts[#parts + 1] = L["AHP_NAMES_LEFT"]:format(naming.left) end
	return concat(parts, " · ")
end

-- The line of the newer scan and its button: the text, whether the button shows.
function View.GetText()
	local house = state.house
	if not house then return "", false end
	local fetch = AH().Lane:State()
	if fetch.house == house then
		if fetch.phase == "receiving" or fetch.phase == "checking" then return L["AHP_GETTING"]:format(fetch.got, fetch.total), false end
		if fetch.phase == "asking" then return L["AHP_ASKING"], false end
	end
	local claim = Model.Offer(house)
	if not claim then return "", false end
	local kb, minutes = Model.Estimate(claim.bytes)
	local text = L["AHP_NEWER"]:format(who(claim.name), age(claim.at), kb, minutes)
	if state.refused == house or fetch.house == house and FAILED[fetch.phase] then
		text = ns.Locales.Sentences(text, L["AHP_GET_FAILED"])
	end
	return text, true
end

---------------------------------------------------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------------------------------------------------
local function count() return state.order and state.order.n or 0 end

local function rowAt(i)
	local index = Model.At(state.order, i)
	local id, price, qty, level, quality = Model.Row(state.sheet, index)
	return { index = index, id = id, price = price, qty = qty, level = level, quality = quality,
		outlier = state.outliers and state.outliers[index] or false }
end

local function priceText(d)
	if d.price == 0 then return "—" end
	local text = ns.Compat.CoinText(d.price) or ns.BankView.MoneyText(d.price)
	if d.outlier then
		text = ns.Assets.IconText("warning", 14, true, Theme.Color("warn")) .. " " .. text
	end
	return text
end

local function nameCell(cell, d)
	local name = ns.Compat.Item.Name(d.id)
	local icon = ns.Compat.Item.Icon(d.id)
	local picture = icon and ("|T%s:%d:%d|t "):format(tostring(icon), View.ICON, View.ICON) or ""
	cell:SetText(picture .. (name and escape(name) or tostring(d.id)))
	if name then ns.BankView.PaintQuality(cell, d.quality) else Theme.Text(cell, "text-3") end
end

function View.Columns()
	return {
		{ id = "price", title = L["ORD_COL_PRICE"], width = 180, align = "RIGHT", mono = true, text = priceText,
			token = function(d) return d.price == 0 and "text-3" or "text-1" end },
		{ id = "name", title = L["COL_NAME"], minWidth = 200, person = false, render = nameCell,
			text = function(d) return ns.Compat.Item.Name(d.id) or tostring(d.id) end },
		{ id = "level", title = L["QUESTS_COL_LEVEL"], width = 70, align = "RIGHT", mono = true,
			text = function(d) return d.level > 0 and tostring(d.level) or "—" end },
		{ id = "available", title = L["AHP_COL_AVAILABLE"], width = 100, align = "RIGHT", mono = true,
			text = function(d) return tostring(d.qty) end },
	}
end

local function itemTip(self)
	local d = self.data
	if not d then return end
	local extra = {}
	if d.price == 0 then extra[#extra + 1] = { text = L["AHP_NO_BUYOUT"], token = "text-3" } end
	if d.outlier then extra[#extra + 1] = { text = L["AHP_DIFFERS"], token = "text-1" } end
	Widgets.Tooltip.Item(self, d.id, nil, extra)
end

local function setupRow(row)
	row:HookScript("OnEnter", itemTip)
	row:HookScript("OnLeave", function() Widgets.Tooltip.HideItem() end)
end

local function updateRow(row, d)
	row:SetAlpha(state.scan and now() - state.scan.at > AH().STALE * AH().DAY and 0.6 or 1)
end

---------------------------------------------------------------------------------------------------------------------
-- Names (SPEC-32 §11.3)
---------------------------------------------------------------------------------------------------------------------
-- The rows on screen ask for the names they lack, once each.
local function askShown(t)
	for _, r in ipairs(t.rows) do
		local d = r.data
		if d and not state.asked[d.id] and not ns.Compat.Item.Name(d.id) then
			if state.askedCount >= View.ASKED_MAX then state.asked, state.askedCount = {}, 0 end
			state.asked[d.id], state.askedCount = true, state.askedCount + 1
			ns.Compat.Item.Request(d.id)
		end
	end
end

local function drawFoot()
	local f = View.frame
	if f then f.foot:SetText(View.FootText()) end
end

-- While the list is sorted by name the names of the whole list are asked for, a few at a time, and it is sorted again as they come.
local function nameRound(naming)
	if state.naming ~= naming or not state.sheet or not shown() then return end
	local n, asked, looked = state.sheet.n, 0, 0
	while naming.cursor <= n and asked < View.REQUESTS and looked < View.LOOKS do
		local id = Model.Row(state.sheet, naming.cursor)
		if not ns.Compat.Item.Name(id) then
			ns.Compat.Item.Request(id)
			asked = asked + 1
		end
		naming.cursor, looked = naming.cursor + 1, looked + 1
	end
	local t = GetTime()
	local asking = naming.cursor <= n
	local quiet = not asking and t - naming.heard >= View.LAST_WAIT
	if naming.arrived > 0 and not state.busy and (quiet or t - naming.sortedAt >= View.RESORT_EVERY) then
		naming.arrived, naming.sortedAt = 0, t
		View:Work(true)
		if state.naming ~= naming then return end
	end
	if quiet and naming.arrived == 0 and not state.busy then
		state.naming = nil
		drawFoot()
		return
	end
	drawFoot()
	ns.Compat.After(View.REQUEST_EVERY, function() nameRound(naming) end)
end

-- After a sort by name: `unnamed` items had no name.
local function startNaming(unnamed)
	if state.naming then
		state.naming.left = unnamed
		if unnamed == 0 then state.naming = nil end
		return
	end
	if unnamed == 0 or state.named then return end
	local t = GetTime()
	local naming = { cursor = 1, left = unnamed, arrived = 0, heard = t, sortedAt = t }
	state.naming, state.named = naming, true       -- once a sheet: a name the server never gives is not asked for for ever
	ns.Compat.After(View.REQUEST_EVERY, function() nameRound(naming) end)
end

---------------------------------------------------------------------------------------------------------------------
-- Reading and sorting, in slices
---------------------------------------------------------------------------------------------------------------------
local function cacheKey() return concat({ state.house, state.src, state.sortKey, state.sortDesc and "d" or "a" }, " ") end

local function cached(key)
	for i, e in ipairs(state.cache) do
		if e.key == key then
			if e.scan ~= state.scan then
				table.remove(state.cache, i)
				return nil
			end
			return e
		end
	end
	return nil
end

local function keep(key, order, unnamed)
	for i, e in ipairs(state.cache) do
		if e.key == key then table.remove(state.cache, i) break end
	end
	table.insert(state.cache, 1, { key = key, scan = state.scan, order = order, unnamed = unnamed })
	while #state.cache > View.CACHE do table.remove(state.cache) end
end

local function apply(order, unnamed, keepOffset)
	state.order = order
	local f = View.frame
	if not f then return end
	f.table:SetSource(count, rowAt, keepOffset)
	if unnamed then startNaming(unnamed) end
	drawFoot()
end

-- Sorts the sheet for the key that is chosen, reading the scan first when the sheet is not here. `again`: the same sort once more
-- (names arrived), the place in the list stays.
function View:Work(again)
	local scan = state.scan
	if not scan then return end
	local key, column, desc = cacheKey(), state.sortKey, state.sortDesc
	local hit = not again and state.sheet and cached(key) or nil
	if hit and (hit.unnamed or 0) == 0 then
		state.gen, state.busy = state.gen + 1, false
		apply(hit.order, hit.unnamed, false)
		return
	end
	state.gen = state.gen + 1
	local gen, house, src = state.gen, state.house, state.src
	state.busy = true
	drawFoot()
	local result = ns.Executor:Run("write", "auction house page", function(pause)
		local function stopped()
			pause()
			return gen ~= state.gen
		end
		if gen ~= state.gen then return end
		local sheet = state.sheet
		if not sheet then
			local why
			sheet, why = Model.Load(scan.blob, stopped)
			if gen ~= state.gen then return end
			if not sheet then
				state.busy = false
				AH().Drop(Model.Realm(src), house, src)  -- a damaged scan goes, and is counted
				View:Refresh()
				return
			end
			state.sheet = sheet
		end
		-- a board of somebody else is compared with the player's own scan (SPEC-32 §8)
		if src == "guild" and state.outliers == nil then
			local mine = Model.Sources(house)
			local marks = false
			if mine and scan.by ~= ns.Compat.Player.GUID() then
				marks = Model.Outliers(sheet, mine.blob, stopped)
				if gen ~= state.gen then return end
			end
			state.outliers = marks or false
		end
		local order, unnamed = Model.Sort(sheet, column, desc, stopped)
		if not order or gen ~= state.gen then return end
		state.busy = false
		keep(key, order, unnamed)
		apply(order, unnamed, again == true)
	end, { key = "auction house page", instance = true, onDrop = function() state.busy = false end })
	if result == "paused" or result == "dropped" then state.busy = false end
end

-- Lets the sheet, the orders and the marks go (the page closed, or another scan is shown).
function View:Release()
	state.gen = state.gen + 1
	state.scan, state.src, state.sheet, state.order, state.outliers = nil, nil, nil, nil, nil
	state.busy, state.naming, state.named = false, nil, nil
	state.cache, state.asked, state.askedCount = {}, {}, 0
	local f = self.frame
	if f then f.table:SetData({}) end
end

-- Another scan of the same house or another house: the sheet goes, the sorts of the other houses stay until their scan changes.
local function forget()
	state.gen = state.gen + 1
	state.sheet, state.order, state.outliers = nil, nil, nil
	state.busy, state.naming, state.named = false, nil, nil
	state.asked, state.askedCount = {}, 0
	View.frame.table:SetData({})
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function drawChips(f)
	local chips = f.chips
	for _, house in ipairs(AH().HOUSES) do chips:SetItemText(house, View.ChipText(house)) end
	chips:Select(state.house)
	for _, house in ipairs(AH().HOUSES) do
		-- a house with no scan is dimmed; the chosen one stays as the control draws it
		chips.buttons[house].label:SetAlpha((house == state.house or Model.Newest(house) ~= nil) and 1 or 0.5)
	end
end

local function drawLines(f)
	f.source:SetText(View.SourceText())
	f.menu:SetShown(#View.MenuItems() > 0)
	local text, button = View.GetText()
	f.getText:SetText(text)
	f.getText:SetShown(text ~= "")
	f.get:SetShown(button)
	local top = (text ~= "") and 106 or 72
	if f.top ~= top then
		f.top = top
		f.table:ClearAllPoints()
		f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
		f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 22)
	end
end

local function emptyText()
	if state.scan then return L["AHP_READING"] end
	return Model.Offer(state.house) and L["AHP_NOT_HELD"] or L["AHP_NONE"]
end

-- Draws what is held now; a scan that changed is read again.
function View:Refresh()
	local f = self.frame
	if not f or not on() then return end
	state.house = state.house or Model.House()
	local scan, src = Model.Shown(state.house, state.pick[state.house])
	local changed = scan ~= state.scan or src ~= state.src
	if changed then
		forget()
		state.scan, state.src = scan, src
	end
	drawChips(f)
	drawLines(f)
	f.table:SetEmptyText(emptyText())
	if state.scan and not state.order and not state.busy then self:Work() end
	drawFoot()
	View.drawn = (View.drawn or 0) + 1
end

function View:SelectHouse(house)
	if not HOUSE_KEY[house] then return false end
	if state.house ~= house then
		state.house, state.refused = house, nil
		self:Refresh()
	end
	return true
end

function View:SelectSource(src)
	if not state.house then return false end
	state.pick[state.house] = src
	self:Refresh()
	return state.src == src
end

function View:SortBy(key)
	local desc = false
	if state.sortKey == key then desc = not state.sortDesc end
	state.sortKey, state.sortDesc = key, desc
	Widgets.SortMemory.Set(View.SORT_MEMORY, key, desc)
	state.naming, state.named = nil, nil
	local f = self.frame
	if not f then return end
	f.table:SetSortMark(key, desc)
	if state.scan then self:Work() end
end

-- The menu of the source: the lists that are held, hiding the author of the board, showing hidden ones again.
function View.MenuItems()
	local items, house = {}, state.house
	if not house then return items end
	local mine, guild = Model.Sources(house)
	if mine then
		items[#items + 1] = { text = L["AHP_MENU_MINE"]:format(age(mine.at)), checked = state.src == "mine",
			onClick = function() View:SelectSource("mine") end }
	end
	if guild then
		items[#items + 1] = { text = L["AHP_MENU_BOARD"]:format(who(guild.who), age(guild.at)), checked = state.src == "guild",
			onClick = function() View:SelectSource("guild") end }
		if guild.by and guild.by ~= ns.Compat.Player.GUID() then
			items[#items + 1] = { text = L["AHP_HIDE"]:format(who(guild.who)), icon = "block",
				onClick = function() AH().Hide(guild.by, true) state.pick[house] = nil View:Refresh() end }
		end
	end
	local hidden = AH().HiddenList()
	sort(hidden)
	for _, guid in ipairs(hidden) do
		local member = ns.Store and ns.Store:MemberByGUID(guid)
		items[#items + 1] = { text = L["AHP_SHOW_AGAIN"]:format(who(member and member.name)), icon = "visibility",
			onClick = function() AH().Hide(guid, false) View:Refresh() end }
	end
	return items
end

function View:Get()
	if not state.house then return false end
	local ok = AH().Lane:Get(state.house)
	state.refused = (not ok) and state.house or nil
	self:Refresh()
	return ok
end

-- The page is opened: the house is chosen anew (Q409) and the sources are the newest ones.
local function opened()
	state.house, state.pick, state.refused = Model.House(), {}, nil
	View:Refresh()
end

function View.Build(f)
	View.frame = f
	local key, desc = Widgets.SortMemory.Get(View.SORT_MEMORY)
	state.sortKey, state.sortDesc = key or "price", desc == true     -- cheapest first, as the game's Browse list
	local segments = {}
	for i, house in ipairs(AH().HOUSES) do segments[i] = { id = house, text = View.HouseName(house) } end
	f.chips = Widgets.Segmented(f, segments, function(house) View:SelectHouse(house) end)
	f.chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	for _, house in ipairs(AH().HOUSES) do
		Widgets.Tooltip.Attach(f.chips.buttons[house], function() return View.ChipTip(house) end, "BOTTOM")
	end
	f.menu = Widgets.IconButton(f, { icon = "expand_more", dense = true, tooltip = { L["AHP_SOURCE_TIP"] },
		onClick = function() Widgets.Menu.Show(f.menu, View.MenuItems(), 280) end })
	f.menu:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -36)
	f.source = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.source:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -44)
	f.source:SetPoint("RIGHT", f.menu, "LEFT", -8, 0)
	f.source:SetWordWrap(false)
	f.get = Widgets.Button(f, { icon = ns.Assets.ActionIcon("AHP_GET"), text = L["AHP_GET"], style = "tonal", dense = true,
		onClick = function() View:Get() end })
	f.get:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -70)
	f.getText = Widgets.Text(f, "Small", "text-1", "LEFT")
	f.getText:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -78)
	f.getText:SetPoint("RIGHT", f.get, "LEFT", -8, 0)
	f.getText:SetWordWrap(false)
	f.foot = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 2)
	f.foot:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.foot:SetWordWrap(false)
	f.table = Widgets.DataTable(f, View.Columns(), { rowHeight = View.ROW_HEIGHT, pool = View.POOL, maxPool = 40,
		emptyIcon = "gavel", emptyText = L["AHP_NONE"], rowSetup = setupRow, rowUpdate = updateRow,
		onSort = function(id) View:SortBy(id) end, onRefresh = askShown })
	f.table:SetSortMark(state.sortKey, state.sortDesc)
	f:SetScript("OnShow", opened)
	f:SetScript("OnHide", function() View:Release() end)
	opened()
end

function View:Open() return ns.Shell ~= nil and ns.Shell:OpenView("auctionhouse") or false end

---------------------------------------------------------------------------------------------------------------------
-- Wiring, only with the switch on
---------------------------------------------------------------------------------------------------------------------
local function changed()
	if shown() then View:Refresh() end
end

local function itemArrived()
	if not (state.sheet and shown()) then return end
	local naming = state.naming
	if naming then
		naming.arrived, naming.heard = naming.arrived + 1, GetTime()
		if naming.left > 0 then naming.left = naming.left - 1 end
	end
	if state.redrawing then return end
	state.redrawing = true
	ns.Compat.After(View.REDRAW_DELAY, function()
		state.redrawing = nil
		if shown() then View.frame.table:Refresh() drawFoot() end
	end)
end

if ns.Shell and ns.addon and ns.OnEnable then
	ns.OnEnable(function()
		if not on() then return end
		ns.Shell:RegisterView("auctionhouse", { label = L["VIEW_AUCTIONHOUSE"], order = 45, dest = "economy",
			visible = on, build = View.Build, redraw = function() View:Refresh() end })
		ns.addon.AuctionHouseView = View
		ns.EmbedEvents(View)
		pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", itemArrived)
		if ns.Bus then
			ns.Bus:On("AH_SCAN", function() if AH().Scan:State().phase == "done" then changed() end end)
			ns.Bus:On("AH_LANE", changed)
			ns.Bus:On("AH_CLAIMS", changed)
			ns.Bus:On("ROSTER_UPDATED", changed)
			ns.Bus:On("GUILD_CHANGED", function()
				View:Release()
				state.house, state.pick, state.refused = nil, {}, nil
				changed()
			end)
		end
	end)
end
