-- BingoView: the "Bingo" page of the Community destination and its windows (M15.4; SPEC-19 §5.5; ui-style §9.9, §9.11).
-- Lua 5.1.
-- Chips Card and Bounties. CARD: the 3 x 3 squares with the goal and "7 / 10" (a done one tinted, with a check), under
-- them who made a bingo this week (an officer may hide one, with Confirm), how long the week has left, and the switch
-- "Share my bingo with the guild" (the first time, a question with Share and Not now). An officer has Choose this
-- week's card until the Wednesday. BOUNTIES: a sortable table (Bounty, Until, Claims, Winners); under it the chosen
-- one, with I did it (the one filled button, with a note) or Withdraw, and for officers New bounty, Claims and winners,
-- Close and Cancel (with Confirm). Shown only while the feature is on for this player.
--   View.GoalText(id), View.LeftText(seconds), View.ResultText(row), View.UntilText(row), View.ErrorText(why)
--   View:SetTab(id), View:Select(id), View:Claim(), View:Withdraw(), View:Press(action, id)
--   View:OpenNew(), View:Save(), View:OpenCard(), View:Toggle(goalId), View:SaveCard(), View:OpenClaims(id),
--   View:Award(guid), View:HideClaim(id), View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.BingoView, ns.modules = View, ns.modules or {}
ns.modules.BingoView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, tonumber, floor, max, min = ipairs, tostring, tonumber, math.floor, math.max, math.min
local concat = table.concat
local DAY, HOUR = 86400, 3600

View.TOOLBAR_HEIGHT = 40
View.CELL_HEIGHT = 64
View.WHEEL_STEP = 40
View.SHARE_HEIGHT = 48      -- the share switch or the question, fixed under the card
View.GAP = 8
View.WIDTH = 560
View.RESULTS_SHOWN = 4
View.RESULT_HEIGHT = 24
View.ROW_HEIGHT = 32
View.BAR_HEIGHT = 132
View.FOOT_HEIGHT = 56
View.DIALOG_WIDTH = 480
View.CLAIMS_SHOWN = 8
View.REFRESH_DELAY = 0.4

View.tab = "card"           -- "card" | "bounties"
View.search = ""
View.selected = nil         -- the id of the chosen bounty
View.armed = nil            -- the action waiting for its second click: "close:<id>", "cancel:<id>", "hide:<id>"
View.picked = {}            -- the goals of the Choose window
View.claimsOf = nil         -- the bounty the Claims window is about

local function G() return ns.Bingo end
local function now() return ns.Compat.ServerTime() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.GoalText(id)
	local goal = ns.BingoGoals.ByID(id)
	if not goal then return "?" end
	local text = L["BINGO_G_" .. id:upper()]
	if text:find("%d", 1, true) then return text:format(goal.n) end
	return text
end

-- "The week ends in 3 days", then in hours.
function View.LeftText(seconds)
	if seconds >= 2 * DAY then return L["BINGO_LEFT_DAYS"]:format(floor(seconds / DAY)) end
	return L["BINGO_LEFT_HOURS"]:format(max(1, floor(seconds / HOUR)))
end

local function nameOf(entry)
	return entry.name and escape(entry.name) or L["BINGO_SOMEBODY"]
end

function View.ResultText(row)
	if row.full then return L["BINGO_RESULT_FULL"]:format(nameOf(row)) end
	if row.lines == 1 then return L["BINGO_RESULT_ONE"]:format(nameOf(row)) end
	return L["BINGO_RESULT_MANY"]:format(nameOf(row), row.lines)
end

function View.UntilText(row)
	if row.state == "cancelled" then return L["BINGO_CANCELLED"] end
	if row.state == "closed" then return L["BINGO_CLOSED"] end
	return ns.Orders.DayText(row["until"])
end

local function names(list)
	local out = {}
	for i, e in ipairs(list) do out[i] = nameOf(e) end
	return concat(out, ", ")
end

local ERRORS = { off = "BINGO_ERR_OFF", authority = "BINGO_ERR_AUTHORITY", guild = "NOT_IN_GUILD",
	demo = "BINGO_ERR_DEMO", title = "BINGO_ERR_TITLE", ["text"] = "BINGO_ERR_TEXT", days = "BINGO_ERR_DAYS",
	max = "BINGO_ERR_MAX", limit = "BINGO_ERR_LIMIT", note = "BINGO_ERR_NOTE", claims = "BINGO_ERR_CLAIMS",
	winners = "BINGO_ERR_WINNERS", rate = "BINGO_ERR_RATE", state = "BINGO_ERR_STATE", missing = "BINGO_ERR_MISSING",
	late = "BINGO_ERR_LATE", card = "BINGO_ERR_CARD" }

function View.ErrorText(why)
	local M = G()
	local limits = { title = M.TITLE_MAX, ["text"] = M.TEXT_MAX, days = M.DAYS_MAX, max = M.WINNERS_MAX,
		limit = M.MAX_BOUNTIES, note = M.NOTE_MAX, claims = M.MAX_CLAIMS, card = M.SIZE }
	local text = L[ERRORS[why] or "BINGO_ERR_OTHER"]
	if limits[why] then return text:format(limits[why]) end
	return text
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
	if self.claimsDialog and self.claimsDialog:IsShown() then self:DrawClaims() end
end

-- The data changed: one redraw after the burst, only while the page is visible.
function View:Changed()
	if self.timer or not (self.frame and self.frame:IsVisible()) then return end
	self.timer = true
	local scheduled = ns.Compat.After(View.REFRESH_DELAY, function()
		View.timer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.timer = nil self:Redraw() end
end

function View:SetTab(id)
	self.tab, self.armed, self.error = id, nil, nil
	self:Redraw()
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.armed, self.error = id, nil, nil end
	if self.frame and self.frame.note then self.frame.note:SetText("") end
	self:Redraw()
end

local function done(self, rec, why)
	self.armed = nil
	self.error = not rec and View.ErrorText(why) or nil
	self:Redraw()
	if not rec then return false, why end
	return true
end

function View:Claim()
	if not self.selected then return false, "missing" end
	local note = self.frame and self.frame.note and self.frame.note:GetText() or ""
	local rec, why = G():Claim(self.selected, note)
	if rec and self.frame then self.frame.note:SetText("") end
	return done(self, rec, why)
end

function View:Withdraw()
	if not self.selected then return false, "missing" end
	return done(self, G():Withdraw(self.selected))
end

-- Close, Cancel bounty and Hide: the first click asks (the button says Confirm), the second one writes it.
function View:Press(action, id)
	local key = action .. ":" .. tostring(id)
	if self.armed ~= key then
		self.armed, self.error = key, nil
		self:Redraw()
		return "armed"
	end
	local M = G()
	local run = action == "close" and M.Close or (action == "cancel" and M.Cancel) or M.Hide
	return done(self, run(M, id))
end

function View:Answer(on)
	G():Answer(on)
	self:Redraw()
end

function View:Open()
	if not (G() and G().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("bingo") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------------------------------------------------
-- A narrow or low window scrolls the card; the share switch stays at the bottom.
local function scroller(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(View.WIDTH, 1)
	scroll:SetScrollChild(page)
	scroll:EnableMouseWheel(true)
	scroll.page, scroll.height = page, 0
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	function scroll:SetContentHeight(h)
		self.height = h
		self.page:SetHeight(max(1, h))
		if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
		local range = max(0, h - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, self:GetVerticalScroll() or 0))
	end
	return scroll
end

local function buildCard(f)
	local c = CreateFrame("Frame", nil, f)
	c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card = c
	c.scroll = scroller(c)
	c.scroll:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.scroll:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, View.SHARE_HEIGHT)
	local page = c.scroll.page
	c.cells = {}
	for i = 1, G().SIZE do
		local cell = CreateFrame("Frame", nil, page)
		cell.fill = Theme.Slice(cell, "rr_fill_12", "surface-1", "BACKGROUND")
		cell.fill:SetAllPoints(cell)
		cell.check = cell:CreateTexture(nil, "ARTWORK")
		cell.check:SetSize(18, 18)
		cell.check:SetTexture(ns.Assets.textures.icons.path)
		cell.check:SetTexCoord(ns.Assets.IconCoords("check"))
		cell.check:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -8, 8)
		cell.goal = Widgets.Text(cell, "Small", "text-1", "LEFT")
		cell.goal:SetJustifyV("TOP")
		cell.goal:SetWordWrap(true)
		cell.goal:SetPoint("TOPLEFT", cell, "TOPLEFT", 8, -8)
		cell.goal:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -8, 26)
		cell.count = Widgets.Text(cell, "Small", "text-2", "LEFT")
		cell.count:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 8, 8)
		c.cells[i] = cell
	end
	c.left = Widgets.Text(page, "Small", "text-3", "LEFT")
	c.results = {}
	for i = 1, View.RESULTS_SHOWN do
		local r = CreateFrame("Frame", nil, page)
		r:SetHeight(View.RESULT_HEIGHT)
		r.name = Widgets.Text(r, "Body", "text-1", "LEFT")
		r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
		r.hide = Widgets.Button(r, { text = L["BINGO_HIDE"], style = "text", dense = true, onClick = function()
			if r.id then View:Press("hide", r.id) end
		end })
		r.hide:SetPoint("RIGHT", r, "RIGHT", 0, 0)
		c.results[i] = r
	end
	c.more = Widgets.Text(page, "Small", "text-3", "LEFT")
	c.switch = Widgets.Switch(c, { onChange = function(on) View:Answer(on) end })
	c.switch:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 4, 4)
	c.switchLabel = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.switchLabel:SetPoint("LEFT", c.switch, "RIGHT", 12, 0)
	c.share = Widgets.Button(c, { icon = ns.Assets.ActionIcon("BINGO_ASK_YES"), text = L["BINGO_ASK_YES"], style = "tonal", dense = true,
		onClick = function() View:Answer(true) end })
	c.share:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 4)
	c.keep = Widgets.Button(c, { text = L["BINGO_ASK_NO"], style = "text", dense = true,
		onClick = function() View:Answer(false) end })
	c.keep:SetPoint("RIGHT", c.share, "LEFT", -8, 0)
	c.ask = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.ask:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 4, 8)
	c.ask:SetPoint("RIGHT", c.keep, "LEFT", -12, 0)
	c.ask:SetWordWrap(true)
end

local function drawCard(f)
	local c, M = f.card, G()
	local week = M.Week(now())
	local width = f:GetWidth() or 0
	if width < 200 then width = View.WIDTH end
	local w = floor((width - 2 * View.GAP) / 3)
	local page = c.scroll.page
	page:SetWidth(width)
	local cells = M:Cells(week)
	View.cells = cells
	for i, cell in ipairs(c.cells) do
		local d = cells[i]
		local row, col = floor((i - 1) / 3), (i - 1) % 3
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", page, "TOPLEFT", col * (w + View.GAP), -row * (View.CELL_HEIGHT + View.GAP))
		cell:SetSize(w, View.CELL_HEIGHT)
		cell.goal:SetText(View.GoalText(d.id))
		Theme.Text(cell.goal, d.done and "on-secondary-container" or "text-1")
		cell.count:SetText(L["BINGO_COUNT"]:format(d.have, d.n))
		Theme.Text(cell.count, d.done and "on-secondary-container" or "text-2")
		Theme.Tint(cell.fill, d.done and "secondary-container" or "surface-1")
		cell.check:SetShown(d.done)
		Theme.Tint(cell.check, "on-secondary-container")
	end
	local y = 3 * (View.CELL_HEIGHT + View.GAP) + 4
	local left = M.WeekStart(week) + 7 * DAY - now()
	local _, chosen = M:Card(week)
	local line = View.LeftText(left)
	if chosen then line = line .. " · " .. L["BINGO_CHOSEN"] end
	c.left:ClearAllPoints()
	c.left:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -y)
	say(c.left, View.error or line, View.error and "err" or "text-3")
	y = y + 22
	local results = M:Results(week)
	View.results = results
	for i, r in ipairs(c.results) do
		local d = results[i]
		r:SetShown(d ~= nil)
		r.id = d and d.id or nil
		if d then
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
			r:SetPoint("RIGHT", page, "RIGHT", 0, 0)
			r.name:SetText(View.ResultText(d))
			r.hide:SetShown(d.canHide)
			r.hide:SetLabel(View.armed == "hide:" .. d.id and L["ORD_CONFIRM"] or L["BINGO_HIDE"])
			y = y + View.RESULT_HEIGHT
		end
	end
	c.more:ClearAllPoints()
	c.more:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -y - 4)
	if #results == 0 then say(c.more, L["BINGO_NOBODY"])
	elseif #results > View.RESULTS_SHOWN then say(c.more, L["BINGO_MORE"]:format(#results - View.RESULTS_SHOWN))
	else say(c.more, "") end
	c.scroll:SetContentHeight(y + 24)
	local asked = M:Asked()
	c.switch:SetShown(asked)
	c.switchLabel:SetShown(asked)
	c.switchLabel:SetText(L["BINGO_SHARE"])
	c.switch:SetOn(ns.Community.Me("bingoShare"), true)
	c.ask:SetShown(not asked)
	c.ask:SetText(L["BINGO_ASK"])
	c.share:SetShown(not asked)
	c.keep:SetShown(not asked)
end

---------------------------------------------------------------------------------------------------------------------
-- The bounties
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	local function muted(r) return r.state == "open" and "text-1" or "text-3" end
	return {
		col("title", "BINGO_COL_BOUNTY", { flex = 1, text = function(r) return escape(r.title) end,
			value = function(r) return r.title end, token = muted }),
		col("until", "BINGO_COL_UNTIL", { width = 130, text = View.UntilText,
			value = function(r) return r["until"] end, token = muted }),
		col("claims", "BINGO_COL_CLAIMS", { width = 80, text = function(r) return tostring(#r.claims) end,
			value = function(r) return #r.claims end, token = muted }),
		col("winners", "BINGO_COL_WINNERS", { width = 160, text = function(r) return names(r.winners) end,
			value = function(r) return #r.winners end, token = muted }),
	}
end

local function buildBounties(f)
	local b = CreateFrame("Frame", nil, f)
	b:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.bounties = b
	f.table = Widgets.DataTable(b, columns(), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 20,
		memory = "community.bounties", emptyIcon = "grid_view", emptyText = L["BINGO_NO_BOUNTIES"],
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end,
		member = function(d)
			local out = {}
			for _, w in ipairs(d.winners) do out[#out + 1] = w.guid end
			return out
		end })
	f.table:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	f.table:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, View.BAR_HEIGHT + 4)
	local bar = CreateFrame("Frame", nil, b)
	bar:SetHeight(View.BAR_HEIGHT)
	bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	bar.line = Widgets.Divider(bar, "BORDER")
	bar.line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
	local function text(style, token, y, height)
		local fs = Widgets.Text(bar, style, token, "LEFT")
		fs:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, -y)
		fs:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
		fs:SetHeight(height)
		fs:SetJustifyV("TOP")
		fs:SetWordWrap(true)
		return fs
	end
	bar.info = text("Body", "text-1", 8, 16)
	bar.body = text("Small", "text-2", 28, 30)
	bar.status = text("Small", "text-3", 62, 28)
	f.note = Widgets.EditBox(bar, { width = 220, dense = true, maxLetters = G().NOTE_MAX,
		placeholder = L["BINGO_NOTE_HINT"], onEnter = function() View:Claim() end })
	f.note:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 4)
	local function button(key, style, onClick)
		return Widgets.Button(bar, { icon = ns.Assets.ActionIcon(key), text = L[key], style = style, dense = true, onClick = onClick })
	end
	bar.claim = button("BINGO_CLAIM", "filled", function() View:Claim() end)
	bar.claim:SetPoint("LEFT", f.note, "RIGHT", 8, 0)
	bar.withdraw = button("BINGO_WITHDRAW", "outlined", function() View:Withdraw() end)
	bar.withdraw:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 4)
	bar.cancel = button("BINGO_CANCEL", "text", function()
		if View.selected then View:Press("cancel", View.selected) end
	end)
	bar.close = button("BINGO_CLOSE_BOUNTY", "text", function()
		if View.selected then View:Press("close", View.selected) end
	end)
	bar.claims = button("BINGO_CLAIMS", "tonal", function()
		if View.selected then View:OpenClaims(View.selected) end
	end)
	f.bar = bar
end

local function drawBounties(f)
	local M = G()
	local needle = View.search ~= "" and Fold(View.search) or nil
	local list = {}
	for _, row in ipairs(M:Bounties()) do
		if not needle or Fold(row.title):find(needle, 1, true) then list[#list + 1] = row end
	end
	View.rows = list
	local sel
	for _, row in ipairs(list) do if row.id == View.selected then sel = row end end
	if not sel then View.selected = nil end
	f.table:SetEmptyText(L[needle and "BINGO_NO_MATCH" or "BINGO_NO_BOUNTIES"])
	f.table:SetData(list, true)
	local bar = f.bar
	for _, b in ipairs({ bar.claim, bar.withdraw, bar.cancel, bar.close, bar.claims }) do b:Hide() end
	f.note:Hide()
	if not sel then
		say(bar.info, L["BINGO_PICK"], "text-3")
		say(bar.body, L["BINGO_REWARD"], "text-3")
		say(bar.status, View.error or "", "err")
		return
	end
	say(bar.info, L["BINGO_BAR_INFO"]:format(escape(sel.title), View.UntilText(sel), sel.max), "text-1")
	say(bar.body, sel["text"] ~= "" and escape((sel["text"]:gsub("\n", " "))) or L["BINGO_REWARD"], "text-2")
	local status, token
	if View.error then status, token = View.error, "err"
	elseif View.armed == "close:" .. sel.id then status, token = L["BINGO_ASK_CLOSE"], "warn"
	elseif View.armed == "cancel:" .. sel.id then status, token = L["BINGO_ASK_CANCEL"], "warn"
	elseif sel.tooMany then status, token = L["BINGO_TOO_MANY"]:format(#sel.winners, sel.max), "warn"
	elseif sel.won then status, token = L["BINGO_YOU_WON"], "ok"
	elseif sel.mine == "open" then status = L["BINGO_YOU_CLAIMED"]
	elseif sel.mine == "withdrawn" then status = L["BINGO_YOU_WITHDREW"]
	else status = L["BINGO_REWARD"] end
	say(bar.status, status, token)
	f.note:SetShown(sel.canClaim)
	bar.claim:SetShown(sel.canClaim)
	bar.withdraw:SetShown(sel.canWithdraw)
	-- the officer's buttons from the right
	local officer = ns.Role ~= nil and ns.Role:IsOfficer()
	bar.cancel:SetShown(sel.canEnd)
	bar.close:SetShown(sel.canEnd)
	bar.claims:SetShown(officer and sel.state ~= "cancelled")
	bar.cancel:SetLabel(View.armed == "cancel:" .. sel.id and L["ORD_CONFIRM"] or L["BINGO_CANCEL"])
	bar.close:SetLabel(View.armed == "close:" .. sel.id and L["ORD_CONFIRM"] or L["BINGO_CLOSE_BOUNTY"])
	local last
	for _, b in ipairs({ bar.cancel, bar.close, bar.claims }) do
		if b:IsShown() then
			b:ClearAllPoints()
			if last then b:SetPoint("RIGHT", last, "LEFT", -4, 0)
			else b:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 4) end
			last = b
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function View.build(f)
	View.frame = f
	f.filter = Widgets.ChipRow(f, function(id) View:SetTab(id) end)
	f.filter:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.filter:SetWidth(220)
	f.choose = Widgets.Button(f, { text = L["BINGO_CHOOSE"], style = "tonal", dense = true,
		onClick = function() View:OpenCard() end })
	f.choose:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.new = Widgets.Button(f, { icon = ns.Assets.ActionIcon("BINGO_NEW"), text = L["BINGO_NEW"], style = "tonal", dense = true,
		onClick = function() View:OpenNew() end })
	f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	buildCard(f)
	buildBounties(f)
	f:SetScript("OnSizeChanged", function() View:Changed() end)
end

function View.refresh(f)
	f.filter:SetItems({ { id = "card", text = L["BINGO_TAB_CARD"] }, { id = "bounties", text = L["BINGO_TAB_BOUNTIES"] } },
		View.tab)
	local card = View.tab == "card"
	f.card:SetShown(card)
	f.bounties:SetShown(not card)
	f.choose:SetShown(card and G():CanChoose() == true)
	f.new:SetShown(not card and ns.Role ~= nil and ns.Role:IsOfficer() == true)
	if card then drawCard(f) else drawBounties(f) end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("bingo", { label = L["VIEW_BINGO"], order = 59, dest = "community", search = true,
		visible = function() return G() ~= nil and G().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function()
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
				G():OnBank()
				View:Redraw()
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
				View.armed, View.error = nil, nil
			end)
			if ns.Roster then f.watching = true ns.Roster:Watch() end
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The "New bounty" window
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordBountyDialog", { width = w, height = 480 })
	local card = d.card
	d:SetTitle(L["BINGO_NEW_TITLE"])
	local function label(text, x, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		fs:SetText(text)
	end
	local function box(x, y, width, letters)
		local e = Widgets.EditBox(card, { width = width, dense = true, maxLetters = letters })
		e:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		return e
	end
	label(L["BINGO_FIELD_TITLE"], 24, 60)
	d.titleBox = box(24, 78, w - 48, G().TITLE_MAX)
	label(L["BINGO_FIELD_TEXT"], 24, 122)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -140)
	d.field:SetSize(w - 48, 96)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(G().TEXT_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() d:Close() end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	label(L["BINGO_FIELD_DAYS"]:format(G().DAYS_MAX), 24, 252)
	d.days = box(24, 270, 96, 2)
	label(L["BINGO_FIELD_WINNERS"]:format(G().WINNERS_MAX), 240, 252)
	d.winners = box(240, 270, 96, 2)
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -320)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { text = L["BINGO_POST"], style = "filled", onClick = function() View:Save() end })
	d.cancel = Widgets.Button(card, { text = L["BINGO_DIALOG_CLOSE"], style = "outlined",
		onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.titleBox, d.edit, d.days, d.winners }, d.ok)
	return d
end

function View:OpenNew()
	local M = G()
	if not (M and M.Enabled() and ns.Role and ns.Role:IsOfficer()) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	d.titleBox:SetText("")
	d.edit:SetText("")
	d.days:SetText(tostring(M.DAYS))
	d.winners:SetText("1")
	say(d.status, L["BINGO_REWARD"])
	d:Open()
	return d
end

function View:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local rec, why = G():Post({ title = d.titleBox:GetText(), ["text"] = d.edit:GetText(),
		days = tonumber(d.days:GetText()) or -1, max = tonumber(d.winners:GetText()) or -1 })
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self.tab, self.selected, self.error = "bounties", rec.id, nil
	self:Redraw()
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- The "Choose this week's card" window
---------------------------------------------------------------------------------------------------------------------
local function drawPick(self)
	local d = self.cardDialog
	local n = 0
	for _, chip in ipairs(d.chips) do
		local on = self.picked[chip.goal] == true
		chip:SetSelected(on)
		if on then n = n + 1 end
	end
	say(d.count, L["BINGO_PICKED"]:format(n, G().SIZE), n == G().SIZE and "text-2" or "warn")
end

local function buildPick()
	local w = View.DIALOG_WIDTH + 80
	local pool = ns.BingoGoals.Pickable()
	local rows = floor((#pool + 1) / 2)
	local d = Widgets.Dialog(UIParent, "AzerothAccordBingoCardDialog", { width = w, height = 136 + rows * 36 + 60 })
	local card = d.card
	d:SetTitle(L["BINGO_CHOOSE"])
	d.count = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.count:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56)
	d.chips = {}
	for i, goal in ipairs(pool) do
		local chip = Widgets.Chip(card, { text = View.GoalText(goal.id), onClick = function(c) View:Toggle(c.goal) end })
		chip.goal = goal.id
		local col, row = (i - 1) % 2, floor((i - 1) / 2)
		chip:SetPoint("TOPLEFT", card, "TOPLEFT", 24 + col * floor((w - 48) / 2), -80 - row * 36)
		d.chips[i] = chip
	end
	d.status = Widgets.Text(card, "Small", "err", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BINGO_SAVE_CARD"), text = L["BINGO_SAVE_CARD"], style = "filled", onClick = function() View:SaveCard() end })
	d.cancel = Widgets.Button(card, { text = L["BINGO_DIALOG_CLOSE"], style = "outlined",
		onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	return d
end

function View:OpenCard()
	local M = G()
	if not (M and M:CanChoose()) then return nil end
	if not self.cardDialog then self.cardDialog = buildPick() end
	self.picked = {}
	for _, id in ipairs(M:Card()) do self.picked[id] = true end
	say(self.cardDialog.status, "", "err")
	drawPick(self)
	self.cardDialog:Open()
	return self.cardDialog
end

function View:Toggle(id)
	self.picked[id] = not self.picked[id] or nil
	if self.cardDialog then drawPick(self) end
end

-- The chosen goals in the order of the deck.
function View:SaveCard()
	local d = self.cardDialog
	if not d then return false, "off" end
	local ids = {}
	for _, goal in ipairs(ns.BingoGoals.Pickable()) do
		if self.picked[goal.id] then ids[#ids + 1] = goal.id end
	end
	local rec, why = G():SetCard(ids)
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self.error = nil
	self:Redraw()
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- The "Claims and winners" window (officers)
---------------------------------------------------------------------------------------------------------------------
local function buildClaims()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordBountyClaimsDialog",
		{ width = w, height = 150 + View.CLAIMS_SHOWN * 36 })
	local card = d.card
	d:SetTitle(L["BINGO_CLAIMS"])
	d.rows = {}
	for i = 1, View.CLAIMS_SHOWN do
		local r = CreateFrame("Frame", nil, card)
		r:SetHeight(32)
		r:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56 - (i - 1) * 36)
		r:SetPoint("RIGHT", card, "RIGHT", -24, 0)
		r.hide = Widgets.Button(r, { text = L["BINGO_HIDE"], style = "text", dense = true, onClick = function()
			if r.id then View:HideClaim(r.id) end
		end })
		r.hide:SetPoint("RIGHT", r, "RIGHT", 0, 0)
		r.award = Widgets.Button(r, { text = L["BINGO_AWARD"], style = "tonal", dense = true, onClick = function()
			if r.guid then View:Award(r.guid) end
		end })
		r.award:SetPoint("RIGHT", r.hide, "LEFT", -4, 0)
		r.name = Widgets.Text(r, "Body", "text-1", "LEFT")
		r.name:SetPoint("LEFT", r, "LEFT", 0, 0)
		r.name:SetPoint("RIGHT", r.award, "LEFT", -8, 0)
		r.name:SetWordWrap(false)
		d.rows[i] = r
	end
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.cancel = Widgets.Button(card, { text = L["BINGO_DIALOG_CLOSE"], style = "outlined",
		onClick = function() d:Close() end })
	d:SetActions({ d.cancel })
	return d
end

function View:DrawClaims()
	local d = self.claimsDialog
	local bounty = self.claimsOf and G():Bounty(self.claimsOf) or nil
	if not (d and bounty) then
		if d then d:Close() end
		return
	end
	-- those still to name first, so the window shows them even when there are many
	local list = {}
	for _, won in ipairs({ false, true }) do
		for _, c in ipairs(bounty.claims) do
			if c.won == won then list[#list + 1] = c end
		end
	end
	for i, r in ipairs(d.rows) do
		local c = list[i]
		r:SetShown(c ~= nil)
		r.guid, r.id = c and c.guid or nil, c and c.id or nil
		if c then
			local text = nameOf(c)
			if c.won then text = L["BINGO_WINNER"]:format(text) end
			if c.note then text = text .. " · " .. escape(c.note) end
			r.name:SetText(text)
			r.award:SetShown(c.canAward)
			r.hide:SetLabel(View.armed == "hide:" .. c.id and L["ORD_CONFIRM"] or L["BINGO_HIDE"])
		end
	end
	local note = #list == 0 and L["BINGO_NO_CLAIMS"] or L["BINGO_REWARD"]
	if #list > View.CLAIMS_SHOWN then note = L["BINGO_MORE"]:format(#list - View.CLAIMS_SHOWN) end
	say(d.status, View.claimError or note, View.claimError and "err" or "text-3")
end

function View:OpenClaims(id)
	if not (G() and G().Enabled() and ns.Role and ns.Role:IsOfficer() and G():Bounty(id)) then return nil end
	if not self.claimsDialog then self.claimsDialog = buildClaims() end
	self.claimsOf, self.claimError, self.armed = id, nil, nil
	self.claimsDialog:Open()
	self:DrawClaims()
	return self.claimsDialog
end

function View:Award(guid)
	if not self.claimsOf then return false, "missing" end
	local rec, why = G():Award(self.claimsOf, guid)
	self.claimError = not rec and View.ErrorText(why) or nil
	self:Redraw()
	if not rec then return false, why end
	return true
end

function View:HideClaim(id)
	local result, why = self:Press("hide", id)
	self.claimError = result == false and View.ErrorText(why) or nil
	self.error = nil
	self:Redraw()
	return result, why
end

if ns.addon then
	ns.addon.BingoView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("BINGO_CHANGED", changed)
		ns.Bus:On("BOUNTY_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.tab, View.search, View.selected, View.armed, View.error = "card", "", nil, nil, nil
			View.claimsOf, View.claimError = nil, nil
			for _, key in ipairs({ "dialog", "cardDialog", "claimsDialog" }) do
				if View[key] then View[key]:Close() end
			end
			changed()
		end)
	end
end
