-- Inbox mode of the Bank view and the plain functions of a request (SPEC-08 BANK-20..BANK-28, SPEC-03 §7). Lua 5.1.
--
-- Inbox lists every request of the guild, for every member: date and time, requester, item, quantity and tip, status,
-- details. It shows the open and approved ones, oldest first until a header sorts the table (ui-style §9.9, M13.8); the
-- chips show the closed ones too, or only the player's own. The requester sees [Cancel] on an open request of their own;
-- an officer sees the moves the request allows ([Approve], [Reject], which asks for the reason, [Fulfilled]) and the
-- "looks delivered" and "looks paid" proposals. On a request of their own account Approve and Fulfilled are disabled and
-- say why (BANK-30; the Guild Master excepted). The tooltip of a row gives the reason, the tip (to those who may see it)
-- and the history. A request closed because its author left the guild says so in its status and tooltip (BANK-29).
-- Handing the item over stays manual (BANK-24), and so does paying a tip (BANK-26): the addon never
-- moves items or gold.
--
-- A request is made in the side panel of the Requests page (UI/BankRequestForm.lua): the item picked from the bank as
-- this character sees it (BANK-25), a link or a number, or nothing for gold.
--
-- Mode.ShowRequest(id, "inbox" | "requests") opens the Inbox on one request (the Action Center, SPEC-13 §2.3);
-- "requests" keeps only the player's own. Mode.Prefill({ item, name, count, reason }) opens the panel filled in (the
-- shopping list's Ask the bank, SPEC-17 §5.8).
--
-- Mode.Choices, Mode.Resolve, Mode.BankLine, Mode.Submit, Mode.Rows and Mode.Act are plain functions (tested offline);
-- the frames only draw and call them.
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Mode = {}
ns.BankRequestsView, ns.modules = Mode, ns.modules or {}
ns.modules.BankRequestsView = Mode

local View = ns.BankView
if not View then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, select, tostring, tonumber, floor, max, min = type, ipairs, pairs, select, tostring, tonumber, math.floor, math.max, math.min

Mode.kind = "withdraw"
Mode.onlyMine = false
Mode.showClosed = false
Mode.picked = nil               -- { id, text }: the bank item chosen from the list, while the box still shows its text
Mode.INBOX_TOP = 76             -- the explanation and the two chips above the list
Mode.PICKER_ROWS = 7

local function now() return ns.Compat and ns.Compat.ServerTime() or 0 end
local function lower(s) return type(s) == "string" and s:lower() or "" end
local function print_(msg) if ns.addon and msg then ns.addon:Print(msg) end end
local function trim(s) return type(s) == "string" and (s:gsub("^%s+", ""):gsub("%s+$", "")) or "" end

---------------------------------------------------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------------------------------------------------
Mode.KindText = ns.BankRequests.KindText   -- the texts of a request are with its data (Data/BankRequests.lua)
function Mode.StatusText(status, left) return L[left and "BANKREQ_STATUS_LEFT" or "BANKREQ_STATUS_" .. tostring(status):upper()] end
local STATUS_TOKEN = { open = "accent-text", approved = "ok", fulfilled = "ok", rejected = "err", cancelled = "text-3" }

Mode.WhatText = ns.BankRequests.WhatText

-- One line of the history for the tooltip: "Approved by Boss, 2 h ago".
function Mode.HistoryLine(h)
	local e = ns.Roster and ns.Roster:ByGUID(h.by)
	local who = e and (e.short or e.name) or "?"
	local ago = ns.Shell and ns.Shell.Ago(max(0, now() - (h.t or 0))) or ""
	if h.left then return L["BANKREQ_HISTORY_LEFT"]:format(ago) end
	return L["BANKREQ_HISTORY_LINE"]:format(Mode.StatusText(h.s), who, ago)
end

---------------------------------------------------------------------------------------------------------------------
-- Picking an item from the bank (BANK-25) and the tip (BANK-26)
---------------------------------------------------------------------------------------------------------------------
-- The bank items a withdrawal can pick: { id, name (nil while not loaded), available, time, author, text }, by name (the
-- names not loaded yet last). `query` keeps the names that contain it, or the item with that number.
function Mode.Choices(query)
	local Req = ns.BankRequests
	if not Req then return {} end
	local q = Fold(trim(query))
	local out = {}
	for id, held in pairs(Req:BankItems()) do
		local name = View.ItemInfo(id).name
		if q == "" or Fold(name):find(q, 1, true) or tostring(id) == q then
			out[#out + 1] = { id = id, name = name, available = held.available, time = held.time, author = held.author,
				text = L["BANKREQ_CHOICE"]:format(name or L["BANK_ITEM_LOADING"]:format(id), held.available) }
		end
	end
	table.sort(out, function(a, b)
		if (a.name == nil) ~= (b.name == nil) then return b.name == nil end   -- names not loaded yet go last
		local c = ns.Normalize.Collate(a.name, b.name)
		if c ~= 0 then return c < 0 end
		return a.id < b.id
	end)
	return out
end

-- The item the box means: the one picked from the list while the box still shows it; else a link or a number; else, for a
-- withdrawal, the only bank item with exactly that name. Returns the item id; nothing for an empty box (gold); or nil and
-- "item" (not an item) or "pick" (several bank items have that name).
function Mode.Resolve(kind, text, picked)
	local Req = ns.BankRequests
	text = trim(text)
	if text == "" or not Req then return nil end
	if picked and picked.text == text then return picked.id end
	local id = Req.ParseItem(text)
	if id then return id end
	if kind == "withdraw" then
		local found, n, wanted = nil, 0, lower(text)
		for _, c in ipairs(Mode.Choices(text)) do
			if lower(c.name) == wanted then found, n = c.id, n + 1 end
		end
		if n == 1 then return found end
		if n > 1 then return nil, "pick" end
	end
	return nil, "item"
end

local function fromBank(held)
	return held and { source = "shared", observedAt = held.time, author = held.author, set = "bank" } or nil
end

-- The line under the item box of a withdrawal: { text, info = the provenance of the snapshot (Data/Provenance.lua) or nil,
-- max = the most the request may ask, for an item the bank shows }.
function Mode.BankLine(text, picked)
	local Req = ns.BankRequests
	local items = Req and Req:BankItems() or {}
	local n, oldest = 0, nil
	for _, held in pairs(items) do
		n = n + 1
		if not oldest or held.time < oldest.time or (held.time == oldest.time and held.author < oldest.author) then oldest = held end
	end
	if n == 0 then return { text = L["BANKREQ_STOCK_EMPTY"] } end
	local id = Mode.Resolve("withdraw", text, picked)
	if not id then return { text = L["BANKREQ_STOCK_PICK"]:format(n), info = fromBank(oldest) } end
	local held = items[id]
	if not held then return { text = L["BANKREQ_STOCK_NONE"], info = fromBank(oldest) } end
	return { text = L["BANKREQ_STOCK"]:format(held.available), info = fromBank(held), max = Req:MaxCount("withdraw", id, items) }
end

-- The quantity box stops at what the bank holds: the capped text when `amountText` asks for more of the item, else nil.
function Mode.CappedAmount(itemText, amountText, picked)
	local Req = ns.BankRequests
	local number = tonumber((tostring(amountText or ""):gsub("%s", "")))
	local id = Mode.Resolve("withdraw", itemText, picked)
	if not (Req and id and number) then return nil end
	local most = Req:MaxCount("withdraw", id)
	if number > most then return tostring(most) end
	return nil
end

-- The tip as typed, in whole gold pieces: nil for none (empty or 0), the amount in copper, or false when it is not a whole
-- number the limit allows.
function Mode.ParseTip(text)
	local Req = ns.BankRequests
	text = (tostring(text or ""):gsub("%s", ""))
	if text == "" then return nil end
	if not (Req and text:find("^%d+$")) then return false end
	local gold = tonumber(text)
	if gold == 0 then return nil end
	local copper = gold * Req.COPPER_PER_GOLD
	if not Req.ValidTip(copper) then return false end
	return copper
end

---------------------------------------------------------------------------------------------------------------------
-- The requesters' ranks (BANK-28): an icon before the name, for officers
---------------------------------------------------------------------------------------------------------------------
Mode.BADGE_ROOM, Mode.BADGE_SIZE = 24, 18
-- rank -> icon (always filled): from the new player to the one who takes the most (owner, 2026-11-30). The shape says
-- the rank; the colour is the requester's class, as the name's (owner, 2026-12-01).
Mode.RANKS = { new = "eco", occasional = "back_hand", regular = "redeem", frequent = "savings", greeder = "money_bag" }

-- Gives each row its requester's `classFile` and, for an officer, `standing` = { rank, asked, received, rejected, last,
-- donated = the player's row of the donations of the same days, nil when nothing it gave counts or the list is not shown,
-- waiting = the row of a player whose deposits all wait for a second witness (SPEC-33 §6) }.
local function addStandings(rows)
	local Req = ns.BankRequests
	local officer = ns.Role ~= nil and ns.Role:IsOfficer()
	local standings = officer and Req:Standings() or {}
	local donated, waiting = {}, {}
	local Log = ns.BankLog
	if officer and Log and Log.DonationsVisible() then
		local rows, waits = Log:Donations({ window = "d90" })
		for _, d in ipairs(rows) do donated[d.key] = d end
		for _, d in ipairs(waits) do waiting[d.key] = d end
	end
	for _, r in ipairs(rows) do
		local e = ns.Roster and ns.Roster:ByGUID(r.requester)
		r.classFile = e and e.classFile or nil
		if officer then
			local key = Req.AccountOf(r.requester)
			local s = standings[key] or { asked = 0, received = 0, rejected = 0 }
			r.standing = { rank = Req.RankOf(s.received), asked = s.asked, received = s.received, rejected = s.rejected,
				last = s.last, donated = donated[key], waiting = waiting[key] }
		end
	end
	return rows
end

-- What the icon says under the mouse.
function Mode.RankLines(d)
	local s = type(d) == "table" and d.standing
	if not s then return nil end
	local lines = { L["BANKRANK_TITLE"]:format(d.name or "?", L["BANKRANK_" .. s.rank:upper()]),
		{ text = L["BANKRANK_PERIOD"]:format(ns.BankRequests.RANK_DAYS), token = "text-3" },
		L["BANKRANK_COUNTS"]:format(s.asked, s.received, s.rejected) }
	local g = s.donated
	if g then
		lines[#lines + 1] = L["BANKRANK_DONATED"]:format(g.deposits, g.items, View.MoneyText(g.gold))
	elseif ns.BankLog and ns.BankLog.DonationsVisible() and not s.waiting then   -- not "nothing": its deposits wait
		lines[#lines + 1] = L["BANKRANK_NO_DONATION"]
	end
	local w = s.waiting or (g and g.waitingDeposits > 0 and g) or nil
	if w then
		lines[#lines + 1] = L["BANKRANK_WAITING"]:format(w.waitingDeposits, w.waitingItems, View.MoneyText(w.waitingGold))
	end
	if s.last then
		lines[#lines + 1] = L["BANKRANK_LAST"]:format(ns.Shell and ns.Shell.Ago(max(0, now() - s.last)) or "")
	end
	return lines
end

-- The class colour of the requester, as the roster's role icons paint it (readable on the light theme too).
local function paintRank(icon, themeId)
	if ns.RosterView then ns.RosterView.PaintRoleIcon(icon, themeId) end
end

local function addBadge(row)
	row.rank = row:CreateTexture(nil, "ARTWORK")
	row.rank:SetTexture(ns.Assets.textures.icons.path)
	row.rank:SetSize(Mode.BADGE_SIZE, Mode.BADGE_SIZE)
	Theme.Call(row.rank, paintRank)
	row.rankHit = CreateFrame("Frame", nil, row)
	row.rankHit:SetSize(Mode.BADGE_SIZE, View.ROW_HEIGHT)
	row.rankHit:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.rankHit:EnableMouse(true)
	Widgets.Tooltip.Attach(row.rankHit, function(hit) return Mode.RankLines(hit:GetParent().data) end, "RIGHT")
end

-- The requester's cell: the rank's icon (officers), then the name in the class colour; `pos` is the column's place.
local function renderName(pos, cell, d, row)
	cell:SetText(d.name or "?")
	Widgets.PaintName(cell, d.classFile)
	local icon = d.standing and Mode.RANKS[d.standing.rank]
	local shown = pos ~= nil and icon ~= nil
	row.rank:SetShown(shown)
	row.rankHit:SetShown(shown)
	if not pos then return end
	local room = shown and Mode.BADGE_ROOM or 0
	cell:ClearAllPoints()
	cell:SetWidth(max(pos.w - room - 8, 1))
	cell:SetPoint("LEFT", row, "LEFT", pos.x + room, 0)
	if not shown then return end
	row.rank.classFile = d.classFile
	ns.Assets.SetIcon(row.rank, icon, true)
	paintRank(row.rank)
	row.rank:ClearAllPoints()
	row.rank:SetPoint("LEFT", row, "LEFT", pos.x, 0)
	row.rankHit:ClearAllPoints()
	row.rankHit:SetPoint("LEFT", row, "LEFT", pos.x, 0)
end

---------------------------------------------------------------------------------------------------------------------
-- Rows and actions
---------------------------------------------------------------------------------------------------------------------
local function describe(r)
	r.what = Mode.WhatText(r)
	r.kindText, r.statusText = Mode.KindText(r.kind), Mode.StatusText(r.status, r.left)
	r.tipText = r.tip and View.MoneyText(r.tip) or nil
end

local function matches(r, query)
	return query == "" or Fold(r.name):find(query, 1, true) or Fold(r.what):find(query, 1, true) or Fold(r.reason):find(query, 1, true)
end

-- The rows of the Inbox, sorted by opts.sort (BankInbox.Sort; oldest first by default): open and approved requests, the
-- closed ones too with opts.showClosed, only this player's with opts.onlyMine; the panel search filters by requester
-- name, item name or reason. Each row adds `what`, `kindText`, `statusText`, `tipText` (when the player may see a tip),
-- the cells `dateText`, `itemText`, `countText` (empty for gold) and `giftText` ("-" without a tip) and, for officers,
-- the proposals `suggestion` and `paid` and the requester's `standing`.
function Mode.Rows(opts)
	opts = opts or {}
	local Inbox = ns.BankInbox
	if not Inbox then return {} end
	local query = Fold(opts.search)
	local out = {}
	for _, r in ipairs(Inbox:Rows({ sort = opts.sort, own = opts.onlyMine, showClosed = opts.showClosed })) do
		describe(r)
		r.dateText = r.created and ns.Dates.Time(r.created) or ""
		if r.itemID then
			r.itemText = View.ItemInfo(r.itemID).name or L["BANK_ITEM_LOADING"]:format(r.itemID)
			r.countText = tostring(r.count or 1)
		else
			r.itemText, r.countText = r.what, ""
		end
		r.giftText = r.tipText or "-"
		if matches(r, query) then out[#out + 1] = r end
	end
	return addStandings(out)
end

-- Opens a request from the text of the form: spec = { kind, item, picked, amount, tip, reason } (strings as typed; picked is
-- Mode.picked). With an item `amount` is how many; without one it is gold (whole gold pieces). The tip (gold) counts for a
-- withdrawal only (of an item: with gold the request is refused, and the form hides the box and sends no tip). Returns true, the text to show and the request's id, or false and the text to show.
function Mode.Submit(spec)
	local Req = ns.BankRequests
	if not Req then return false, L["BANKREQ_ERR_GUILD"] end
	local number = tonumber((tostring(spec.amount or ""):gsub("%s", "")))
	local request = { kind = spec.kind, reason = spec.reason }
	local id, bad = Mode.Resolve(spec.kind, spec.item, spec.picked)
	if bad then return false, L["BANKREQ_ERR_" .. bad:upper()] end
	if id then
		request.itemID = id
		request.count = number and floor(number) or 1
	else
		if not number then return false, L["BANKREQ_ERR_AMOUNT"] end
		request.amount = floor(number) * 10000
	end
	if spec.kind == "withdraw" then
		local tip = Mode.ParseTip(spec.tip)
		if tip == false then return false, L["BANKREQ_ERR_TIP"] end
		request.tip = tip
	end
	local rec, why, most = Req:Create(request)
	if not rec then
		if why == "stock" then return false, L["BANKREQ_ERR_STOCK"]:format(most) end
		local text = L["BANKREQ_ERR_" .. tostring(why):upper()]
		return false, text ~= "BANKREQ_ERR_" .. tostring(why):upper() and text or L["BANKREQ_ERR_OTHER"]:format(tostring(why))
	end
	if rec.tip then return true, L["BANKREQ_SENT_TIP"]:format(View.MoneyText(rec.tip)), rec.id end
	return true, L["BANKREQ_SENT"], rec.id
end

-- A button of a row: action = "cancel", "approved", "rejected" or "fulfilled" (`note` is the officer's reason of a
-- rejection). Returns true, or false and a reason.
function Mode.Act(id, action, note)
	local Req = ns.BankRequests
	if not Req then return false, "guild" end
	local rec, why
	if action == "cancel" then rec, why = Req:Cancel(id) else rec, why = Req:Decide(id, action, note) end
	return rec and true or false, why
end

local function clearSearch()
	View.search = ""
	if ns.Shell and ns.Shell.SetSearchText then ns.Shell:SetSearchText("bank", "") end
end

-- Opens the Inbox with the request `id` marked and scrolled to. Returns false when the Bank view did not open.
function Mode.Reveal(id)
	clearSearch()
	View.mode = "inbox"
	View:ResetScroll()
	if not (ns.Shell and ns.Shell:OpenView("bank")) then return false end
	Mode.focus = id
	View:Redraw()
	local t = View:Table()
	for i, r in ipairs(t and t:GetData() or {}) do   -- in the order of the table, sorted or not
		if r.id == id then t:SetOffset(i - 1) break end
	end
	return true
end

-- Opens the Bank view on one request (a row of the Action Center, a notice): `where` is "inbox" (an officer's: every
-- request) or "requests" (the player's own requests only). A closed request switches the closed ones on.
function Mode.ShowRequest(id, where)
	local officer = ns.Role ~= nil and ns.Role:IsOfficer()
	Mode.onlyMine = not (where == "inbox" and officer)
	local held = id and ns.Store and ns.Store:Get("bankreq", id)
	Mode.showClosed = held ~= nil and held.status ~= "open" and held.status ~= "approved"
	return Mode.Reveal(id)
end

-- Opens the request panel prefilled (the shopping list's "Ask the bank", SPEC-17 §5.8): a withdrawal of `item`, `count`
-- (the caller gives min(missing, available)) and `reason`; the player checks it and presses Send. spec = { item, name,
-- count, reason }. Returns true when the panel opened.
function Mode.Prefill(spec)
	if type(spec) ~= "table" or type(spec.item) ~= "number" then return false end
	clearSearch()
	View.mode = "requests"
	View:ResetScroll()
	if not (ns.Shell and ns.Shell:OpenView("bank")) then return false end
	local Form = ns.BankRequestForm
	return Form ~= nil and Form:Open({ item = spec.item, name = spec.name, count = spec.count, reason = spec.reason,
		note = L["BANKREQ_PREFILLED"] })
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
-- The lines of a row's tooltip: what, the reason, the tip and its payment hint, the history, the officer's note
-- (Widgets.Tooltip content).
function Mode.TooltipLines(d)
	if type(d) ~= "table" then return nil end
	local lines = { d.what or "" }
	if d.left then lines[#lines + 1] = { text = L["BANKREQ_LEFT_LINE"]:format(d.name or "?"), token = "text-3" } end
	if d.reason then lines[#lines + 1] = d.reason end
	if d.tipText then lines[#lines + 1] = { text = L["BANKREQ_GIFT_LINE"]:format(d.tipText), token = "accent-text" } end
	if d.suggestion then lines[#lines + 1] = { text = Mode.SuggestionText(d.suggestion, d.suggestionByOne), token = "ok" } end
	if d.paid then lines[#lines + 1] = { text = Mode.PaidText(d.paid, d.paidByOne), token = "ok" } end
	for _, h in ipairs(d.history or {}) do lines[#lines + 1] = { text = Mode.HistoryLine(h), token = "text-3" } end
	if d.note then lines[#lines + 1] = { text = L["BANKREQ_NOTE"]:format(d.note), token = "err" } end
	local zone = ns.Dates.RealmTip(d.created)   -- the clock of the date column
	if zone then lines[#lines + 1] = { text = zone, token = "text-3" } end
	return lines
end

local BUTTON_TEXT = { cancel = "BANKREQ_CANCEL", approved = "BANKREQ_APPROVE", rejected = "BANKREQ_REJECT", fulfilled = "BANKREQ_FULFILL" }
local BUTTON_GAP = 4

-- Why a change of a request was refused (Req:Cancel, Req:Decide), as words; any other reason (the Store's) says only
-- that it could not be saved: the internal code is never shown (review U-08).
Mode.REFUSALS = { missing = "BANKREQ_ACT_MISSING", status = "BANKREQ_ACT_STATUS", owner = "BANKREQ_ACT_OWNER",
	officer = "BANKREQ_ACT_OFFICER", own = "BANKREQ_ACT_OWN", guild = "BANKREQ_ACT_GUILD", player = "BANKREQ_ACT_GUILD" }

function Mode.RefusalText(why)
	return L[Mode.REFUSALS[why] or "BANKREQ_ACT_OTHER"]
end

-- Mode.Act for a click: says in the chat why it was refused and draws the page again.
function Mode.Press(id, action, note)
	local ok, why = Mode.Act(id, action, note)
	if not ok then print_(L["BANKREQ_ERR_ACT"]:format(Mode.RefusalText(why))) end
	View:Redraw()
	return ok, why
end

-- A click on a button or a menu entry. A rejection asks for its reason first; "cancel" and "fulfilled" close the request
-- for good, so they ask twice ("press, then Confirm"). Returns "armed" after the first press.
Mode.CONFIRMED = { cancel = true, fulfilled = true }

function Mode.Click(d, action)
	if action == "rejected" and ns.BankRequestForm then
		Mode.confirmArm = nil
		return ns.BankRequestForm:AskReason(d)
	end
	if not Mode.CONFIRMED[action] then
		Mode.confirmArm = nil
	elseif not Widgets.Confirmed(Mode, d.id .. ":" .. action) then
		View:Redraw()
		return "armed"
	end
	return Mode.Press(d.id, action)
end

local function actionText(d, action)
	return L[Widgets.IsArmed(Mode, d.id .. ":" .. action) and "CONFIRM_BUTTON" or BUTTON_TEXT[action]]
end

-- What a row's button says under the mouse: why it is disabled, its name when it shows its icon only, else nothing.
function Mode.ButtonTip(b)
	if b.blocked then
		if b.iconOnly then return { b:GetLabel(), L["BANKREQ_OWN_TIP"] } end
		return L["BANKREQ_OWN_TIP"]
	end
	return b.iconOnly and b:GetLabel() or nil
end

-- The four buttons of a row (cancel and the officer's three moves, all on an officer's own open request), each with the icon of its action, at the row's right end.
local function addButtons(row)
	row.buttons = {}
	for n = 1, 4 do
		local b = Widgets.Button(row, { style = "tonal", compact = true, icon = "check", height = Widgets.HEIGHT.small,
			onClick = function(self)
				local d = self:GetParent().data
				if not (d and self.action) then return end
				Mode.Click(d, self.action)
			end })
		b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
		-- a disabled button says why (BANK-30); one without its label names itself under the mouse
		if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
		Widgets.Tooltip.Attach(b, function(self) return Mode.ButtonTip(self) end, "TOP")
		row.buttons[n] = b
	end
end

-- The buttons of a row's request, from the right; when their labels do not fit in the column (`room` wide), icons only.
local function fillButtons(row, d, room)
	local actions = {}
	if d.canCancel then actions[#actions + 1] = "cancel" end
	for _, m in ipairs(d.moves) do actions[#actions + 1] = m end
	local need = 0
	for n, b in ipairs(row.buttons) do
		local action = actions[n]
		b.action = action
		if action then
			b:SetIconName(ns.Assets.ActionIcon(BUTTON_TEXT[action]))
			b:SetLabel(L[BUTTON_TEXT[action]])
			need = need + b:LabelledWidth() + BUTTON_GAP
			b.blocked = d.blocked ~= nil and d.blocked[action] == true
			b.armed = not b.blocked and Widgets.IsArmed(Mode, d.id .. ":" .. action)
			b:SetEnabled(not b.blocked)
			b:Show()
		else
			b:Hide()
		end
	end
	local x = -BUTTON_GAP
	for n = #row.buttons, 1, -1 do
		local b = row.buttons[n]
		if b.action then
			-- an armed button always shows its word, so the question is seen
			if b.armed then b:SetLabel(L["CONFIRM_BUTTON"]) end
			b:SetIconOnly(need > room and not b.armed)
			b:ClearAllPoints()
			b:SetPoint("RIGHT", row, "RIGHT", x, 0)
			x = x - b:GetWidth() - BUTTON_GAP
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The columns (ui-style §9.9)
---------------------------------------------------------------------------------------------------------------------
-- The last column but one: the proposals, else the kind and the reason.
function Mode.DetailText(d)
	local hints = {}
	if d.suggestion then hints[#hints + 1] = Mode.SuggestionText(d.suggestion, d.suggestionByOne) end
	if d.paid then hints[#hints + 1] = Mode.PaidText(d.paid, d.paidByOne) end
	if #hints > 0 then return table.concat(hints, "   "), true end
	return d.reason and (d.kindText .. " - " .. d.reason) or d.kindText, false
end

local function field(key) return function(d) return d[key] end end
local function created(d) return d.created end
local function statusColumn(width)
	return { id = "status", title = L["BANKREQ_COL_STATUS"], width = width, text = field("statusText"),
		token = function(d) return d.left and "text-3" or STATUS_TOKEN[d.status] or "text-2" end }
end
local function buttonsColumn(width)
	return { id = "actions", title = "", width = width, sortable = false, text = function() return "" end }
end

-- The requester's column: its cell is drawn by the table's rowUpdate (renderName), with the badge before the name.
local function nameColumn()
	return { id = "name", title = L["BANKREQ_COL_WHO"], flex = 1.4, text = function(d) return d.name or "?" end,
		render = function(cell, d) cell:SetText(d.name or "?") end }
end

View.ITEM_MIN = 160   -- the least width of the inbox's Item column (#389)

local function inboxColumns()
	return {
		{ id = "date", title = L["BANKREQ_COL_DATE"], tip = ns.Dates.ColumnTip(), width = 150, mono = true, text = field("dateText"), value = created,
			token = function() return "text-3" end },
		nameColumn(),
		-- the item takes the free width first and is never narrower than ITEM_MIN (#389)
		{ id = "what", title = L["BANKREQ_COL_ITEM"], flex = 2.4, minWidth = View.ITEM_MIN, text = field("itemText"),
			token = function() return "accent-text" end },
		{ id = "count", title = L["BANKREQ_COL_COUNT"], width = 44, align = "RIGHT", mono = true, text = field("countText"),
			value = function(d) return d.itemID and (d.count or 1) or nil end },
		{ id = "gift", title = L["BANKREQ_COL_GIFT"], width = 64, align = "RIGHT", mono = true, text = field("giftText"),
			value = function(d) return d.tip end, token = function() return "accent-text" end },
		statusColumn(112),
		{ id = "detail", title = L["BANKREQ_COL_DETAIL"], flex = 1.0, text = function(d) return (Mode.DetailText(d)) end,
			token = function(d) return select(2, Mode.DetailText(d)) and "accent-text" or "text-3" end },
		buttonsColumn(244),
	}
end

-- The same moves as the row's buttons, in its right-click menu (review U-06).
local function requestMenu(d)
	local items = {}
	local actions = {}
	if d.canCancel then actions[#actions + 1] = "cancel" end
	for _, m in ipairs(d.moves) do actions[#actions + 1] = m end
	for _, action in ipairs(actions) do
		if not (d.blocked and d.blocked[action]) then   -- the menu has no disabled entries: the row's button says why
			items[#items + 1] = { text = actionText(d, action), onClick = function() Mode.Click(d, action) end }
		end
	end
	return items
end

-- The table of requests: the buttons and the tooltip on each row, the one the Action Center opened selected.
local function buildTable(f, columns, memory, sort, top)
	f.table = Widgets.DataTable(f, columns, { rowHeight = View.ROW_HEIGHT, pool = 12, maxPool = 60, memory = memory,
		sort = sort, isSelected = function(d) return Mode.focus == d.id end, emptyIcon = "inbox",
		member = function(d) return d.requester end, menu = requestMenu,
		-- the empty Inbox names the Requests page: the button makes a request there (review U-05)
		emptyAction = { text = L["BANKREQ_NEW"], icon = "plus",
			onClick = function() if ns.BankRequestForm then ns.BankRequestForm:Open() end end },
		onRefresh = function(t) if not f.canRequest then t.emptyButton:Hide() end end,
		rowSetup = function(row)
			addButtons(row)
			addBadge(row)
			Widgets.Tooltip.Attach(row, function(self)
				return self.data and ns.MemberCard.ClickHint(Mode.TooltipLines(self.data), self.data.requester) or nil
			end, "RIGHT")
		end,
		rowUpdate = function(row, d)
			-- the badge goes where the table put the name's column (the cell's render runs before this)
			for i, c in ipairs(columns) do
				if c.id == "name" then renderName(f.table.pos and f.table.pos[i], row.cells[i], d, row) end
			end
			local at = f.table and f.table.pos and f.table.pos[#columns]   -- the column of the buttons, the last one
			fillButtons(row, d, at and at.w > 0 and at.w or columns[#columns].width)
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.table:SetScript("OnHide", function() Mode.focus, Mode.confirmArm = nil, nil end)
end

local function drawRows(f, rows, emptyText)
	f.table:SetEmptyText(emptyText)
	f.table:SetData(rows, true)
	View.rowsShown = f.table:GetData()
	return #rows
end

-- The hint, saying when only one player saw the entry it rests on (SPEC-33 MET-23).
local function hint(text, byOne)
	return byOne and (text .. " · " .. L["BANKREQ_SEEN_BY_ONE"]) or text
end

-- "Looks delivered: Bob took Linen Cloth x20, 3 h ago" for the log entry that matches a request.
function Mode.SuggestionText(e, byOne)
	local Log = ns.BankLog
	local what
	if Log and e.tab == Log.MONEY_TAB then
		what = View.MoneyText(e.count)
	else
		local info = View.ItemInfo(e.itemID)
		what = (info.name or L["BANK_ITEM_LOADING"]:format(e.itemID)) .. " x" .. e.count
	end
	local ago = ns.Shell and ns.Shell.Ago(max(0, now() - e.t)) or ""
	return hint(L["BANKREQ_LOOKS_DONE"]:format(e.name, what, ago), byOne)
end

-- "Looks paid: Bob deposited 5g, 1 h ago" for the deposit that looks like the payment of a tip (BANK-26).
function Mode.PaidText(e, byOne)
	local ago = ns.Shell and ns.Shell.Ago(max(0, now() - e.t)) or ""
	return hint(L["BANKREQ_LOOKS_PAID"]:format(e.name, View.MoneyText(e.count), ago), byOne)
end

local inbox = {}

local function filterChip(f, key, field_)
	return Widgets.Chip(f, { text = L[key], icon = ns.Assets.ActionIcon(key), onClick = function(chip)
		chip:SetSelected(not chip:IsSelected())
		Mode[field_] = chip:IsSelected()
		View:ResetScroll()
		View:Redraw()
	end })
end

function inbox.build(f)
	f.explain = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.explain:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -2)
	f.explain:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.mine = filterChip(f, "BANKREQ_ONLY_MINE", "onlyMine")
	f.mine:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(Mode.INBOX_TOP - 40))
	f.closed = filterChip(f, "BANKREQ_SHOW_CLOSED", "showClosed")
	f.closed:SetPoint("LEFT", f.mine, "RIGHT", 8, 0)
	buildTable(f, inboxColumns(), "bank.inbox", { id = "date" }, Mode.INBOX_TOP)
end

local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() end

function inbox.refresh(f)
	f.explain:SetText(L[isOfficer() and "BANKREQ_INBOX_EXPLAIN" or "BANKREQ_INBOX_EXPLAIN_MEMBER"])
	f.mine:SetSelected(Mode.onlyMine)
	f.closed:SetSelected(Mode.showClosed)
	local rows = Mode.Rows({ search = View.search, onlyMine = Mode.onlyMine, showClosed = Mode.showClosed })
	f.canRequest = View.search == ""
	return drawRows(f, rows, f.canRequest and L["BANKREQ_INBOX_EMPTY"] or L["BANK_NO_MATCH"])
end

View.AddMode("inbox", {
	label = L["BANK_MODE_INBOX"], icon = "inbox", order = 22, build = inbox.build, refresh = inbox.refresh, search = true,
	badge = function() return ns.BankInbox and ns.BankInbox.PendingCount() or 0 end,
})

if ns.addon then
	ns.addon.BankRequestsView = Mode
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set) if set == "bankreq" then View:Changed() end end)
		ns.Bus:On("BANKREQ_CHANGED", function() View:Changed() end)
		ns.Bus:On("GUILD_CHANGED", function() Mode.picked, Mode.focus = nil, nil end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("bankrequest", function(id, mode) if ns.BankRequestsView then ns.BankRequestsView.ShowRequest(id, mode) end end)
