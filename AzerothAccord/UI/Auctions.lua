-- AuctionView: the Auctions chip of the Board mode, the "New auction" window and the auctions on the member card (M13.10;
-- SPEC-17 §9.5). Lua 5.1.
-- The Board mode (UI/Board.lua) shows this part when its chip "Auctions" is chosen: a table of the auctions (item, best
-- bid and bidder, bids, time left, seller) and, under it, the bar of the selected one: the amount (filled with the best
-- bid plus the minimum raise) and Bid, or the seller's Sold to <name> / Not sold / Withdraw (after Not sold also Sold to
-- the next bidder, #469), or the winner's Deal done.
-- Every step asks once: the second click (Confirm) writes it. A line warns that Accord does not trade, until "Got it".
-- Only with the switch "auctions". Nothing here changes the game (ECO-01).
--   View.StatusText(row), View.StatusToken(row), View.LeftText(row), View.TipLines(row), View.GoldText(n)   tested offline
--   View.HaveGold(amount)           the gold line of a bid's question and its token
--   View:Press(id, action, guid)    first click: "armed"; second: true, or false and a reason ("bid" reads the amount)
--   View:OpenNew(opts), View:Place(), View:Open(id), View:Select(id)
--   View.CardLines(guid)            the seller's running auctions for the "Market" section of the member card
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.AuctionView, ns.modules = View, ns.modules or {}
ns.modules.AuctionView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, tonumber, max, floor = type, ipairs, pairs, tostring, tonumber, math.max, math.floor
local concat = table.concat

View.ROW_HEIGHT = 36
View.WARNING_HEIGHT = 36
View.BAR_HEIGHT = 112
View.WIDTH, View.HEIGHT = 460, 520
View.ICON = 20

View.selected = nil
View.armed = nil             -- { id, action, guid }

local function A() return ns.Auction end
local function now() return ns.Compat.ServerTime() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function redraw() if ns.MarketView then ns.MarketView:Redraw() end end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.GoldText(n) return L["AUC_GOLD"]:format(tonumber(n) or 0) end

function View.ItemText(row) return L["ORD_ITEM"]:format(row.count, escape(row.itemName)) end

function View.LeftText(row)
	if row.state == "closing" then return L["AUC_CLOSING"] end
	if row.state ~= "open" then return "" end
	local left = row.left
	if left >= 86400 then return L["BRD_DAYS_LEFT"]:format(floor(left / 86400)) end
	if left >= 3600 then return L["BRD_HOURS_LEFT"]:format(floor(left / 3600)) end
	return L["AUC_MINUTES_LEFT"]:format(max(1, floor(left / 60)))
end

function View.BestText(row)
	if not row.best then return L["AUC_START_AT"]:format(View.GoldText(row.start)) end
	return L["AUC_BEST"]:format(View.GoldText(row.best.amount), escape(row.bestName))
end

function View.StatusText(row)
	local st = row.state
	if st == "closed" then
		return L["AUC_ST_CLOSED"]:format(escape(row.sellerName), escape(row.winnerName), View.GoldText(row.price))
	end
	if st == "sold" then
		if row.my and row.my.state == "done" and row.my.guid == row.winner then
			return L["BRD_HALF"]:format(escape(row.winnerName), escape(row.sellerName))
		end
		return L["AUC_ST_SOLD"]:format(escape(row.winnerName), View.GoldText(row.price))
	end
	if st == "ended" then
		if row.winner then return L["AUC_ST_ENDED"]:format(escape(row.winnerName), View.GoldText(row.price)) end
		return L["AUC_ST_NOBID"]
	end
	if st == "unsold" then return L["AUC_ST_UNSOLD"] end
	if st == "withdrawn" then return L["BRD_ST_WITHDRAWN"] end
	return View.BestText(row)
end

function View.StatusToken(row)
	local st = row.state
	if st == "closed" then return "ok" end
	if st == "unsold" or st == "withdrawn" then return "text-3" end
	if st == "sold" or st == "ended" then return "accent-text" end
	return row.best and "text-1" or "text-3"
end

function View.TipLines(row)
	local out = { View.ItemText(row) }
	out[#out + 1] = { text = L["AUC_TIP_BY"]:format(escape(row.sellerName)), token = "text-2" }
	out[#out + 1] = { text = L["AUC_TIP_START"]:format(View.GoldText(row.start), View.GoldText(row.step)), token = "text-2" }
	if row.note then out[#out + 1] = { text = L["ORD_NOTE_OF"]:format(escape(row.sellerName), escape(row.note)) } end
	out[#out + 1] = { text = L["AUC_TIP_BIDS"]:format(row.bidCount), token = "text-3" }
	ns.MarketView.PriceTip(out, row.item, true)   -- this player's own, per unit; no room for a column (issue #844)
	if row.my then out[#out + 1] = { text = L["AUC_TIP_MINE"]:format(View.GoldText(row.my.amount)), token = "text-3" } end
	out[#out + 1] = { text = View.StatusText(row), token = View.StatusToken(row) }
	return out
end

local ERRORS = { off = "AUC_ERR_OTHER", guild = "NOT_IN_GUILD", item = "AUC_ERR_ITEM", bound = "AUC_ERR_BOUND",
	bags = "AUC_ERR_BAGS", count = "ORD_ERR_COUNT", start = "AUC_ERR_START", step = "AUC_ERR_STEP", hours = "AUC_ERR_HOURS",
	note = "ORD_ERR_NOTE", limit = "AUC_ERR_LIMIT", rate = "ORD_ERR_RATE", missing = "AUC_ERR_MISSING",
	state = "BRD_ERR_STATE", own = "AUC_ERR_OWN", closed = "AUC_ERR_CLOSED", amount = "AUC_ERR_AMOUNT", low = "AUC_ERR_LOW",
	raise = "AUC_ERR_RAISE" }

function View.ErrorText(why, row)
	local M = A()
	if why == "count" then return L[ERRORS[why]]:format(M.QTY_MAX) end
	if why == "note" then return L[ERRORS[why]]:format(M.NOTE_MAX) end
	if why == "hours" then return L[ERRORS[why]]:format(M.HOURS_MIN, M.HOURS_MAX) end
	if why == "limit" then return L[ERRORS[why]]:format(M.MAX_OPEN) end
	if why == "start" or why == "amount" then return L[ERRORS[why]]:format(M.GOLD_MAX) end
	if why == "step" then return L[ERRORS[why]]:format(M.STEP_MAX) end
	if why == "low" then return L[ERRORS[why]]:format(View.GoldText(row and row.minBid or 0)) end
	return L[ERRORS[why] or "AUC_ERR_OTHER"]
end

function View.ActionText(row, action, name)
	if action == "sell" or action == "next" then return L["AUC_DO_SELL"]:format(escape(name or "?")) end
	return L["AUC_DO_" .. action:upper()]
end

-- The line under the question of a bid (issue #468): what this character carries, and the token: "warn" when the bid is
-- higher. nil when the client does not say. It only informs: a bid is a promise, it is never refused for this.
function View.HaveGold(amount)
	local copper = ns.Compat.Player.Money()
	if not copper then return nil end
	return L["AUC_HAVE_GOLD"]:format(ns.BankView.MoneyText(copper)), (amount * 10000 > copper) and "warn" or "text-3"
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:IsArmed(id, action, guid)
	local a = self.armed
	return a ~= nil and a.id == id and a.action == action and (guid == nil or a.guid == guid)
end

function View:Select(id)
	if self.selected ~= id then
		self.selected = id
		self.armed, self.error = nil, nil
		local row = id and A():Get(id)
		if self.part and row then self.part.amount:SetText(tostring(row.minBid)) end
	end
	redraw()
end

-- The first click on a step asks (the button says Confirm), the second one does it.
function View:Press(id, action, guid)
	if not self:IsArmed(id, action, guid) then
		self:Select(id)
		self.armed, self.error = { id = id, action = action, guid = guid }, nil
		redraw()
		return "armed"
	end
	self.armed = nil
	local rec, why
	if action == "bid" then
		local amount = self.part and tonumber(self.part.amount:GetText()) or self.amount
		rec, why = A():Bid(id, amount)
	else
		rec, why = A():Act(id, action, guid)
	end
	if not rec then
		self.error = View.ErrorText(why, A():Get(id))
		redraw()
		return false, why
	end
	self.error = nil
	local row = A():Get(id)
	if self.part and row then self.part.amount:SetText(tostring(row.minBid)) end
	redraw()
	return true
end

-- The seller, or the winner for the player's own auction: the one door (Data/Reach.lua, issue #455).
function View:Whisper(guid) return guid ~= nil and ns.Reach.WhisperSay(guid) or false end

function View:Open(id)
	local M = A()
	if not (M and M.Enabled() and ns.MarketView and ns.BoardView) then return false end
	ns.BoardView.side = "auctions"
	local row = id and M:Get(id)
	if row then
		self.selected, self.armed, self.error = row.id, nil, nil
		ns.MarketView.search = ""
	end
	local shown = ns.MarketView:Open("board")
	if row and self.part then self.part.amount:SetText(tostring(row.minBid)) end
	redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The part of the Board mode
---------------------------------------------------------------------------------------------------------------------
local function pos(i) return View.part.table.pos and View.part.table.pos[i] end

local function renderItem(cell, row, frame)
	cell:SetText(View.ItemText(row))
	local live = row.state == "open" or row.state == "closing" or row.state == "ended" or row.state == "sold"
	Theme.Text(cell, View.selected == row.id and "on-secondary-container" or (live and "text-1" or "text-3"))
	local p = pos(1)
	if p then
		cell:ClearAllPoints()
		cell:SetWidth(max(p.w - View.ICON - 16, 1))
		cell:SetPoint("LEFT", frame, "LEFT", p.x + View.ICON + 8, 0)
	end
end

local function columns()
	local function col(id, key, opts)
		opts.id, opts.title, opts.sortable = id, key and L[key] or "", key ~= nil
		return opts
	end
	return {
		col("item", "ORD_COL_ITEM", { flex = 2, render = renderItem, value = function(r) return r.itemName end }),
		col("best", "AUC_COL_BEST", { flex = 2, text = View.StatusText, token = View.StatusToken,
			value = function(r) return r.best and r.best.amount or r.start end }),
		col("bids", "AUC_COL_BIDS", { width = 56, mono = true, text = function(r) return tostring(r.bidCount) end,
			value = function(r) return r.bidCount end }),
		col("left", "AUC_COL_LEFT", { width = 80, text = View.LeftText,
			value = function(r) return (r.state == "open" or r.state == "closing") and r.left or nil end }),
		col("seller", "AUC_COL_SELLER", { flex = 1, text = function(r) return escape(r.sellerName) end,
			token = function(r) return r.online and "text-1" or "text-3" end }),
	}
end

local function setupRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(View.ICON, View.ICON)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

local function updateRow(row, d)
	local i = pos(1)
	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", row, "LEFT", i and i.x or 8, 0)
	local icon = ns.Compat.Item.Icon(d.item)
	if icon then row.icon:SetTexture(icon) row.icon:Show() else row.icon:Hide() end
end

local function buildBar(part)
	local bar = CreateFrame("Frame", nil, part)
	bar:SetHeight(View.BAR_HEIGHT)
	bar:SetPoint("BOTTOMLEFT", part, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", part, "BOTTOMRIGHT", 0, 0)
	bar.line = Widgets.Divider(bar, "BORDER")
	bar.line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
	bar.info = Widgets.Text(bar, "Body", "text-1", "LEFT")
	bar.info:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, -10)
	bar.info:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	bar.info:SetWordWrap(false)
	bar.detail = Widgets.Text(bar, "Small", "text-3", "LEFT")
	bar.detail:SetPoint("TOPLEFT", bar.info, "BOTTOMLEFT", 0, -6)
	bar.detail:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	bar.detail:SetWordWrap(false)
	bar.gold = Widgets.Text(bar, "Small", "text-3", "LEFT")
	bar.gold:SetPoint("TOPLEFT", bar.detail, "BOTTOMLEFT", 0, -4)
	bar.gold:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	bar.gold:SetWordWrap(false)
	part.amount = Widgets.EditBox(bar, { width = 120, dense = true, maxLetters = 6, placeholder = L["AUC_AMOUNT"],
		onEnter = function() if View.selected then View:Press(View.selected, "bid") end end })
	part.amount:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 4)
	bar.whisper = Widgets.Button(bar, { icon = ns.Assets.ActionIcon("NEW_WHISPER"), text = L["NEW_WHISPER"], style = "text", dense = true, onClick = function()
		local row = View.selected and A():Get(View.selected)
		if not row then return end
		View:Whisper(row.mine and row.winner or row.seller)
	end })
	bar.whisper:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 4)
	bar.buttons = {}
	part.foot = bar
end

local function barButton(bar, action)
	local b = bar.buttons[action]
	if b then return b end
	local quiet = action == "withdraw" or action == "unsold" or action == "unconfirm"
	b = Widgets.Button(bar, { text = L["ORD_CONFIRM"], style = quiet and "outlined" or "tonal", dense = true,
		onClick = function(self) if View.selected then View:Press(View.selected, action, self.guid) end end })
	bar.buttons[action] = b
	return b
end

local function drawBar(part, row)
	local bar = part.foot
	for _, b in pairs(bar.buttons) do b:Hide() end
	say(bar.gold, "")
	if not row then
		say(bar.info, L["AUC_PICK"], "text-3")
		say(bar.detail, View.error or "", "err")
		part.amount:Hide()
		bar.whisper:Hide()
		return
	end
	say(bar.info, L["AUC_BAR_INFO"]:format(View.ItemText(row), escape(row.sellerName), View.StatusText(row)), "text-1")
	local armed = View.armed and View.armed.id == row.id and View.armed
	if View.error then say(bar.detail, View.error, "err")
	elseif armed then
		local amount = tonumber(part.amount:GetText()) or 0
		local price = nil
		for _, step in ipairs(row.actions) do
			if step.action == armed.action and step.guid == armed.guid then price = step.amount end
		end
		say(bar.detail, L["AUC_ASK_" .. armed.action:upper()]:format(armed.action == "bid" and View.GoldText(amount)
			or escape(A().NameOf(armed.guid)), View.GoldText(price)), "warn")
		if armed.action == "bid" then
			local text, token = View.HaveGold(amount)
			if text then say(bar.gold, text, token) end
		end
	else
		local notes = {}
		if row.note then notes[#notes + 1] = L["ORD_NOTE_OF"]:format(escape(row.sellerName), escape(row.note)) end
		if row.my then notes[#notes + 1] = L["AUC_TIP_MINE"]:format(View.GoldText(row.my.amount)) end
		notes[#notes + 1] = L["AUC_TIP_START"]:format(View.GoldText(row.start), View.GoldText(row.step))
		say(bar.detail, concat(notes, " · "), "text-3")
	end
	local canBid = false
	for _, a in ipairs(row.actions) do if a.action == "bid" then canBid = true end end
	part.amount:SetShown(canBid)
	local last = canBid and part.amount or nil
	for _, step in ipairs(row.actions) do
		local b = barButton(bar, step.action)
		b.guid = step.guid
		local name = step.guid and A().NameOf(step.guid) or nil
		b:SetLabel(View:IsArmed(row.id, step.action, step.guid) and L["ORD_CONFIRM"] or View.ActionText(row, step.action, name))
		b:ClearAllPoints()
		if last then b:SetPoint("LEFT", last, "RIGHT", 8, 0)
		else b:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 4) end
		b:Show()
		last = b
	end
	bar.whisper:SetShown(not row.mine or row.winner ~= nil)
end

-- Builds the part inside the frame `f` of the Board mode, under its toolbar.
function View.Build(f, top)
	local part = CreateFrame("Frame", nil, f)
	part:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	part:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	View.part = part
	part.warning = CreateFrame("Frame", nil, part)
	part.warning:SetHeight(View.WARNING_HEIGHT)
	part.warning:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
	part.warning:SetPoint("TOPRIGHT", part, "TOPRIGHT", 0, 0)
	part.warning.ok = Widgets.Button(part.warning, { text = L["BRD_GOT_IT"], style = "text", height = Widgets.HEIGHT.small,
		onClick = function() View:SetWarned() redraw() end })
	part.warning.ok:SetPoint("RIGHT", part.warning, "RIGHT", -4, 0)
	part.warning.text = Widgets.Text(part.warning, "Small", "warn", "LEFT")
	part.warning.text:SetPoint("LEFT", part.warning, "LEFT", 4, 0)
	part.warning.text:SetPoint("RIGHT", part.warning.ok, "LEFT", -8, 0)
	part.warning.text:SetText(L["AUC_WARNING"])
	buildBar(part)
	part.table = Widgets.DataTable(part, columns(), { rowHeight = View.ROW_HEIGHT, pool = 20, maxPool = 60,
		memory = "market.auctions", emptyIcon = "gavel", emptyText = L["AUC_EMPTY"], rowSetup = setupRow, rowUpdate = updateRow,
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end,
		member = function(d) return { d.seller, d.winner } end })
	part:Hide()
	return part
end

local function warnBook()
	local data = ns.GuildKey and ns.GuildKey:Current() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.econ) ~= "table" then data.econ = {} end
	return data.econ
end

function View:Warned()
	local e = warnBook()
	return e ~= nil and e.auctionWarned == true
end

function View:SetWarned()
	local e = warnBook()
	if e then e.auctionWarned = true end
end

function View.Refresh(part)
	local warn = not View:Warned()
	part.warning:SetShown(warn)
	local top = warn and View.WARNING_HEIGHT or 0
	part.table:ClearAllPoints()
	part.table:SetPoint("TOPLEFT", part, "TOPLEFT", 0, -top)
	part.table:SetPoint("BOTTOMRIGHT", part, "BOTTOMRIGHT", 0, View.BAR_HEIGHT + 4)
	local search = ns.MarketView and ns.MarketView.search
	local list = A():List({ search = search })
	View.rows = list
	local selected = nil
	for _, row in ipairs(list) do if row.id == View.selected then selected = row end end
	if not selected then View.selected, View.armed = nil, nil end
	part.table:SetEmptyText(L[(search and search ~= "") and "AUC_NO_MATCH" or "AUC_EMPTY"])
	part.table:SetData(list, true)
	drawBar(part, selected)
end

---------------------------------------------------------------------------------------------------------------------
-- The "New auction" window
---------------------------------------------------------------------------------------------------------------------
local function buildNew()
	local w = View.WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordAuctionDialog", { width = w, height = View.HEIGHT })
	local card = d.card
	d:SetTitle("")
	d.title:SetText(L["AUC_NEW_TITLE"])
	local function label(key, x, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		fs:SetText(L[key])
		return fs
	end
	local function field(y, x, width, letters, placeholder)
		local e = Widgets.EditBox(card, { width = width, dense = true, maxLetters = letters, placeholder = placeholder })
		e:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		return e
	end
	label("AUC_FROM_BAGS", 24, 60)
	d.item = Widgets.Select(card, { width = w - 48, placeholder = L["AUC_PICK_ITEM"],
		onSelect = function() end })
	d.item:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -78)
	label("ORD_COUNT", 24, 124)
	d.count = field(142, 24, 96, 3)
	label("AUC_HOURS", 140, 124)
	d.hours = field(142, 140, 96, 2, L["AUC_HOURS_HINT"]:format(A().HOURS))
	label("AUC_START", 24, 188)
	d.start = field(206, 24, 120, 6)
	label("AUC_STEP", 164, 188)
	d.step = field(206, 164, 120, 5, "1")
	label("ORD_NOTE", 24, 252)
	d.note = field(270, 24, w - 48, A().NOTE_MAX)
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -320)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("AUC_START_BUTTON"), text = L["AUC_START_BUTTON"], style = "filled", onClick = function() View:Place() end })
	d.cancel = Widgets.Button(card, { text = L["ORD_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.count, d.hours, d.start, d.step, d.note }, d.ok)
	return d
end

function View:OpenNew(opts)
	local M = A()
	if not (M and M.Enabled()) then return nil end
	if not self.dialog then self.dialog = buildNew() end
	local d = self.dialog
	opts = opts or {}
	local choices = {}
	for _, it in ipairs(M.Listable()) do
		choices[#choices + 1] = { id = it.item, text = L["AUC_BAG_LINE"]:format(escape(it.name), it.count) }
	end
	d.item:SetChoices(choices)
	local pick = opts.item or (choices[1] and choices[1].id) or nil
	if pick then d.item:Select(pick, true) end
	d.count:SetText("1")
	d.hours:SetText("")
	d.start:SetText("")
	d.step:SetText("")
	d.note:SetText("")
	say(d.status, #choices > 0 and L["AUC_NEW_HINT"] or L["AUC_NO_ITEMS"], #choices > 0 and "text-3" or "warn")
	d:Open()
	return d
end

-- Writes the auction of the window. Returns the record, or false and a reason.
function View:Place()
	local d = self.dialog
	if not d then return false, "off" end
	local hours, step = d.hours:GetText(), d.step:GetText()
	local rec, why = A():Post({ item = d.item:Selected(), count = tonumber(d.count:GetText()) or -1,
		start = tonumber(d.start:GetText()) or -1, step = step ~= "" and (tonumber(step) or -1) or nil,
		hours = hours ~= "" and (tonumber(hours) or -1) or nil, note = d.note:GetText() })
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	if ns.addon then ns.addon:Print(L["AUC_POSTED"]) end
	redraw()
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- The member card
---------------------------------------------------------------------------------------------------------------------
function View.CardLines(guid)
	local out = {}
	if not (A() and A().Enabled()) then return out end
	for _, row in ipairs(A():OfMember(guid)) do
		local id = row.id
		out[#out + 1] = { text = L["AUC_CARD_LINE"]:format(View.ItemText(row), View.BestText(row), View.LeftText(row)),
			action = true, onClick = function() View:Open(id) end }
	end
	return out
end

if ns.addon then
	ns.addon.AuctionView = View
	if ns.Bus then
		ns.Bus:On("AUCTION_CHANGED", function()
			if not (A() and A().Enabled()) then return end
			if ns.MemberCard then ns.MemberCard:Refresh() end
			if ns.MarketView and ns.BoardView and ns.BoardView.side == "auctions" then ns.MarketView:Changed() end
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.selected, View.armed, View.error = nil, nil, nil
			if View.dialog then View.dialog:Close() end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("auction", function(id) if ns.AuctionView then ns.AuctionView:Open(id) end end)
