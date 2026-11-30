-- Reputation view (SPEC-07 LIKE-04, LIKE-08; SPEC-04 §2). Lua 5.1.
--
-- The view has modes, chosen in the "Show" menu of its toolbar (Widgets.ModeMenu, M13.7); a mode is { label, order, available() -> bool, build(frame),
-- refresh(frame) } and later steps add theirs with View.AddMode (the social index, the group map, suggested teammates).
-- A mode that is not available (for example a part reserved to officers, SPEC-10 Q3) is not in the menu.
--
-- Likes (LIKE-08): a table with one row per account of the guild, by likes until a header sorts it (ui-style §9.9),
-- visible to every member. The total of
-- an account is the same on every one of its characters and never says who gave it (LIKE-04). A row shows (owner,
-- 2026-11-30) a heart with what the player did (outlined: not given, a click gives it, confirmed by a second click
-- within LIKE_CONFIRM seconds, since a like cannot be taken back; filled: given; a clock: waiting for an officer,
-- LIKE-05; none on the player's own account), a badge by the share of likes in the colour of its level (View.BadgeFor;
-- a broken heart without likes), the account's main (or its character in the guild with the highest level) with "+n"
-- for its other characters, that character's level and rank, when the account was last online and the total. A click
-- on a row opens the member card in the Roster view. The panel's search box filters by any character name.
--
-- View.LikeRows(opts) is a plain function of the roster, the account groups and the ledger (tested offline); the frames
-- only draw what it returns. The member card gets a Likes section from here too (LIKE-01, LIKE-04).
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ReputationView, ns.modules = View, ns.modules or {}
ns.modules.ReputationView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min

View.ROW_HEIGHT = 36
View.TOOLBAR_HEIGHT = 40
View.MARK = 16                 -- the room of the class mark before a name
View.REFRESH_DELAY = 0.4
View.LIKE_CONFIRM = 8          -- seconds a first click on [Like] waits for the second one
View.BADGE_ROOM = 26           -- the room of the badge before a name in Likes
View.BADGE_SIZE = 18
-- The badges of the likes (owner, 2026-11-30): by the share of the likes out of the guild's players with a character in
-- one of the top View.TOP_RANKS ranks (Guild Master and the four below). { up to this percent, icon }
View.TOP_RANKS = 5
View.BADGES = { { 10, "kid_star" }, { 25, "military_tech" }, { 50, "workspace_premium" }, { 75, "emoji_events" },
	{ 100, "crown" } }
View.NO_BADGE = "heart_broken"   -- without likes
-- The colour of each level (owner, 2026-11-30), on a light theme darkened until it can be seen (Theme.Readable).
View.BADGE_COLORS = {
	heart_broken = { 0.72, 0.50, 0.31 },       -- brown
	kid_star = { 1, 1, 1 },                    -- white
	military_tech = { 0.20, 0.82, 0.38 },      -- green
	workspace_premium = { 0.28, 0.60, 1 },     -- blue
	emoji_events = { 0.72, 0.48, 0.98 },       -- purple
	crown = { 1, 0.56, 0.10 },                 -- orange
}

View.modes = {}                -- id -> { id, label, order, available, build, refresh, frame }
View.mode = "likes"
View.sort = { key = "likes", desc = true }   -- the order of LikeRows
View.search = ""
View.armed = nil               -- { guid, at }: the [Like] clicked once

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function now() return ns.Compat and ns.Compat.Now() or 0 end

---------------------------------------------------------------------------------------------------------------------
-- Modes
---------------------------------------------------------------------------------------------------------------------
function View.AddMode(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	def.id = id
	def.order = def.order or 100
	View.modes[id] = def
	if View.frame then View:Redraw() end
	return true
end

-- The modes that are available now, in order.
function View:ModeList()
	local list = {}
	for _, m in pairs(self.modes) do
		if m.available == nil or m.available() then list[#list + 1] = m end
	end
	table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.id < b.id end)
	return list
end

-- Every table starts from its top again (a new mode, a new search).
function View:ResetScroll()
	for _, m in pairs(self.modes) do
		if m.frame and m.frame.table then m.frame.table.offset = 0 end
	end
end

function View:SetMode(id)
	local m = self.modes[id]
	if not m or (m.available and not m.available()) then return false end
	self.mode = id
	self:ResetScroll()
	if self.frame then self:Redraw() end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Likes: the rows (a plain function, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The badge of `total` likes among `players`: the icon and the percentage (100 at most); without likes the broken heart.
function View.BadgeFor(total, players)
	if type(total) ~= "number" or total <= 0 then return View.NO_BADGE, 0 end
	local share = min(100, total * 100 / max(players or 0, 1))
	for _, b in ipairs(View.BADGES) do
		if share <= b[1] then return b[2], floor(share + 0.5) end
	end
end

-- One row per account with at least one character in the guild:
--   { key, guid (the character shown), name, classFile, level, rank, rankIndex (of that character), online, hours (the
--     fewest since a character was online), chars (in the guild), names (every name, for the search), total, state
--     ("can" | "given" | "pending" | "self" | "nobody"), place (1-based by likes, ties share it), top (has a character
--     in the top ranks), players (the accounts with `top`), badge, percent }
-- opts.search filters by any character name; opts.sort = { key = "likes" | "name", desc }.
function View.LikeRows(opts)
	opts = opts or {}
	local R, Likes = ns.Roster, ns.Likes
	if not (R and Likes) then return {} end
	local byKey, list = {}, {}
	for _, e in ipairs(R:Members()) do
		if type(e.guid) == "string" and not e.notInGuild then
			local chars = Likes:AccountChars(e.guid)
			local key = chars[1]
			for _, g in ipairs(chars) do if g < key then key = g end end
			local row = byKey[key]
			if not row then
				row = { key = key, chars = 0, names = {}, total = Likes:Total(e.guid), state = Likes:StateOf(e.guid) }
				byKey[key] = row
				list[#list + 1] = row
			end
			row.chars = row.chars + 1
			row.names[#row.names + 1] = e.short or e.name or "?"
			if e.online then row.online = true end
			local hours = e.lastOnlineHours
			if hours and (not row.hours or hours < row.hours) then row.hours = hours end
			if e.rankIndex and e.rankIndex < View.TOP_RANKS then row.top = true end
			-- the character shown: the account's main when it is in the guild, else the highest level
			local main = ns.Accounts and ns.Accounts:MainOf(e.guid)
			local isMain = main ~= nil and main.guid == e.guid and not main.hint and #chars > 1
			if not row.guid or isMain or (not row.isMain and (e.level or 0) > (row.level or 0)) then
				row.guid, row.name, row.classFile, row.level, row.isMain = e.guid, e.short or e.name or "?", e.classFile, e.level, isMain
				row.rank, row.rankIndex = e.rankName, e.rankIndex
			end
		end
	end
	local players = 0
	for _, row in ipairs(list) do if row.top then players = players + 1 end end
	for _, row in ipairs(list) do
		row.players = players
		row.badge, row.percent = View.BadgeFor(row.total, players)
	end
	local ranked = {}
	for i, row in ipairs(list) do ranked[i] = row end
	table.sort(ranked, function(a, b) return a.total > b.total end)
	for i, row in ipairs(ranked) do
		if i > 1 and row.total == ranked[i - 1].total then row.place = ranked[i - 1].place else row.place = i end
	end
	local query = lower(opts.search)
	local out = {}
	for _, row in ipairs(list) do
		local keep = query == ""
		if not keep then
			for _, n in ipairs(row.names) do if lower(n):find(query, 1, true) then keep = true break end end
		end
		if keep then out[#out + 1] = row end
	end
	local sort = opts.sort or View.sort
	table.sort(out, function(a, b)
		if sort.key == "name" then
			if lower(a.name) ~= lower(b.name) then
				if sort.desc then return lower(a.name) > lower(b.name) end
				return lower(a.name) < lower(b.name)
			end
		elseif a.total ~= b.total then
			if sort.desc == false then return a.total < b.total end
			return a.total > b.total
		end
		if lower(a.name) ~= lower(b.name) then return lower(a.name) < lower(b.name) end
		return a.key < b.key
	end)
	return out
end

-- The first click on [Like] arms it, the second one within LIKE_CONFIRM seconds gives the like. Returns "armed",
-- "given" or the reason Likes:Give refused it.
-- With the switch "bulletin" (M14.5) the first click opens the confirmation dialog instead, with the optional note of a
-- kudos (UI/Kudos.lua): it returns "dialog", and the dialog's Like calls View:GiveLike.
function View:LikeClicked(guid)
	local Kd = ns.Kudos
	if Kd and Kd.Enabled() and ns.KudosView and not (ns.Demo and ns.Demo:IsActive()) then
		self.armed = nil
		if ns.KudosView:OpenLike(guid) then return "dialog" end
	end
	local a = self.armed
	if not (a and a.guid == guid and now() - a.at <= View.LIKE_CONFIRM) then
		self.armed = { guid = guid, at = now() }
		if self.frame and self.frame:IsVisible() then self:Redraw() end   -- the button says "Confirm?" at once
		if ns.MemberCard then ns.MemberCard:Refresh() end
		return "armed"
	end
	self.armed = nil
	return self:GiveLike(guid)
end

-- Gives the like (with the note of a kudos and its signature, M14.5) and says so in the chat. Returns "given" or the
-- reason it was refused.
function View:GiveLike(guid, note, signed)
	local ok, why
	if ns.Kudos then ok, why = ns.Kudos:Give(guid, note, signed) else ok, why = ns.Likes:Give(guid) end
	if ns.addon then
		local e = ns.Roster and ns.Roster:ByGUID(guid)
		local name = e and (e.short or e.name) or "?"
		if ok then
			ns.addon:Print((ns.Likes:StateOf(guid) == "given" and L["REP_GIVEN_MSG"] or L["REP_QUEUED_MSG"]):format(name))
		end
	end
	self:Changed()
	if ns.MemberCard then ns.MemberCard:Refresh() end
	return ok and "given" or why
end

function View:IsArmed(guid)
	local a = self.armed
	return a ~= nil and a.guid == guid and now() - a.at <= View.LIKE_CONFIRM
end

---------------------------------------------------------------------------------------------------------------------
-- Likes: the frame
---------------------------------------------------------------------------------------------------------------------
local likes = {}

local function likesRows() return View.LikeRows({ search = View.search, sort = View.sort }) end

local function paintMark(mark, classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then Widgets.PaintClassMark(mark, c.r, c.g, c.b) else Widgets.ClearClassMark(mark) end
end

-- The name cell of a row with a class mark before it: the cell moves right of the mark (`column` is its index).
function View.RenderName(t, column, cell, d, row, room, text)
	room = room or View.MARK
	cell:SetText(text or d.name)
	Widgets.PaintName(cell, d.classFile)
	local pos = t and t.pos and t.pos[column]
	if pos then
		cell:ClearAllPoints()
		cell:SetWidth(max(pos.w - room - 8, 1))
		cell:SetPoint("LEFT", row, "LEFT", pos.x + room, 0)
		row.mark:ClearAllPoints()
		row.mark:SetPoint("LEFT", row, "LEFT", pos.x + (room - View.MARK) / 2, 0)   -- the square stays centred
	end
	paintMark(row.mark, d.classFile)
end

-- The name of a row in Likes: "(you)" on the player's own account, "+n" for the other characters of an account.
function View.LikeName(d)
	local text = d.name
	if d.chars > 1 then text = text .. "  +" .. (d.chars - 1) end
	if d.state == "self" then text = L["REP_NAME_YOU"]:format(text) end
	return text
end

local function paintBadge(icon, themeId)
	local c = icon.badge and View.BADGE_COLORS[icon.badge]
	if c then icon:SetVertexColor(Theme.Readable(c[1], c[2], c[3], themeId, Theme.MARK_CONTRAST)) end
end

-- The badge before the name, instead of the class square.
local function renderLikeName(t, column, cell, d, row)
	View.RenderName(t, column, cell, d, row, View.BADGE_ROOM, View.LikeName(d))
	local pos = t and t.pos and t.pos[column]
	Widgets.ClearClassMark(row.mark)
	row.badge:SetShown(pos ~= nil)
	row.badgeHit:SetShown(pos ~= nil)
	if not pos then return end
	ns.Assets.SetIcon(row.badge, d.badge, d.badge ~= View.NO_BADGE)
	row.badge.badge = d.badge
	paintBadge(row.badge)
	row.badge:ClearAllPoints()
	row.badge:SetPoint("LEFT", row, "LEFT", pos.x, 0)
	row.badgeHit:ClearAllPoints()
	row.badgeHit:SetPoint("LEFT", row, "LEFT", pos.x, 0)
end

local function likeColumns(f)
	return {
		{ id = "action", title = "", width = 32, sortable = false, text = function() return "" end },
		{ id = "name", title = L["REP_COL_NAME"], flex = 1.5, value = function(d) return d.name end,
			render = function(cell, d, row) renderLikeName(f.table, 2, cell, d, row) end },
		{ id = "level", title = L["COL_LEVEL"], width = 60, value = function(d) return d.level end,
			text = function(d) return d.level and tostring(d.level) or "" end },
		{ id = "rank", title = L["COL_RANK"], flex = 0.8, value = function(d) return d.rankIndex end,
			text = function(d) return d.rank or "" end },
		{ id = "lastOnline", title = L["COL_LAST_ONLINE"], width = 110,
			value = function(d) if d.online then return -1 end return d.hours end,
			text = function(d) return d.online and L["ONLINE"] or ns.RosterModel.LastOnlineText(d.hours) end,
			token = function(d) return d.online and "ok" or "text-3" end },
		{ id = "likes", title = L["REP_COL_LIKES"], width = 80, align = "RIGHT", mono = true,
			value = function(d) return d.total end, text = function(d) return tostring(d.total) end,
			token = function() return "accent-text" end },
	}
end

-- The heart by state: { icon, filled, colour token, the tooltip's key }; armed it is a check.
View.HEARTS = {
	can = { "favorite", false, "text-2", "REP_LIKE_TIP" },
	armed = { "check", false, "accent-text", "CARD_LIKE_CONFIRM" },
	given = { "favorite", true, "accent-text", "CARD_LIKE_GIVEN" },
	pending = { "schedule", false, "text-3", "CARD_LIKE_PENDING" },
}

local function likeSetup(row)
	row.mark = Widgets.ClassMark(row, 8)
	row.badge = row:CreateTexture(nil, "ARTWORK")
	row.badge:SetTexture(ns.Assets.textures.icons.path)
	row.badge:SetSize(View.BADGE_SIZE, View.BADGE_SIZE)
	Theme.Call(row.badge, paintBadge)
	-- what the badge says, under the mouse; a click is the row's
	row.badgeHit = CreateFrame("Button", nil, row)
	row.badgeHit:SetSize(View.BADGE_SIZE, View.ROW_HEIGHT)
	row.badgeHit:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.badgeHit:SetScript("OnClick", function(b) View:OpenCard(b:GetParent().data) end)
	Widgets.Tooltip.Attach(row.badgeHit, function(b)
		local d = b:GetParent().data
		if not d then return nil end
		return { d.total > 0 and L["REP_BADGE_TIP"]:format(d.percent, d.players) or L["REP_BADGE_NONE"] }
	end, "RIGHT")
	-- the Like button is a heart without a background (owner, 2026-11-30)
	row.like = Widgets.IconButton(row, { icon = "favorite", dense = true, onClick = function(b)
		local d = b:GetParent().data
		if d.state == "can" then View:LikeClicked(d.guid) end
	end })
	row.like:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.like:SetPoint("LEFT", row, "LEFT", 8, 0)
	Widgets.Tooltip.Attach(row.like, function(b) return b.tip end, "RIGHT")
end

local function likeUpdate(row, d)
	local state = d.state
	if state == "can" and View:IsArmed(d.guid) then state = "armed" end
	local look = View.HEARTS[state]
	row.like:SetShown(look ~= nil)
	if not look then return end
	row.like.look = state
	ns.Assets.SetIcon(row.like.icon, look[1], look[2])
	Theme.Tint(row.like.icon, look[3])
	row.like.tip = state == "can" and { L["REP_LIKE"], L[look[4]] } or { L[look[4]] }
end

function likes.build(f)
	f.explain = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.explain:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -2)
	f.explain:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.explain:SetText(L["REP_LIKES_EXPLAIN"])
	f.table = Widgets.DataTable(f, likeColumns(f), { rowHeight = View.ROW_HEIGHT, pool = 14, maxPool = 60,
		memory = "reputation.likes", sort = { id = "likes", desc = true }, rowSetup = likeSetup, rowUpdate = likeUpdate,
		onRowClick = function(d) View:OpenCard(d) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
end

function likes.refresh(f)
	local rows = likesRows()
	f.table:SetEmptyText(View.search ~= "" and L["REP_NO_MATCH"] or L["REP_EMPTY"])
	f.table:SetData(rows, true)
	View.rowsShown = f.table:GetData()
	return #rows
end

View.AddMode("likes", { label = L["REP_MODE_LIKES"], order = 10, build = likes.build, refresh = likes.refresh, search = true })

---------------------------------------------------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------------------------------------------------
function View:OpenCard(d)
	if not (d and d.guid) then return false end
	if ns.Shell then ns.Shell:OpenView("roster") end
	return ns.MemberCard and ns.MemberCard:ShowGUID(d.guid) or false
end

function View:Build(f)
	self.frame = f
	local bar = Widgets.ModeMenu(f, function(id) View:SetMode(id) end, { label = L["NAV_SHOW"] })
	bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.bar = bar
	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f:SetScript("OnShow", function() View:Redraw() end)
	self:Redraw()
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local list = self:ModeList()
	local current = self.modes[self.mode]
	if not current or (current.available and not current.available()) then
		current = list[1]
		self.mode = current and current.id or "likes"
	end
	local items = {}
	for i, m in ipairs(list) do items[i] = { id = m.id, text = m.label } end
	f.bar:SetItems(items, self.mode)
	f.bar:SetShown(#list > 1)
	f.body:ClearAllPoints()
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, #list > 1 and -View.TOOLBAR_HEIGHT or 0)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	for id, m in pairs(self.modes) do
		if m.frame and id ~= self.mode then m.frame:Hide() end
	end
	if current then
		if not current.frame then
			current.frame = CreateFrame("Frame", nil, f.body)
			current.frame:SetAllPoints(f.body)
			current.build(current.frame)
		end
		current.frame:Show()
		if current.refresh then current.refresh(current.frame) end
	end
	self.drawn = (self.drawn or 0) + 1
end

function View:Scroll(delta)
	local m = self.modes[self.mode]
	local t = m and m.frame and m.frame.table
	if not t then return false end
	local before = t.offset
	t:SetOffset(before + delta)
	return t.offset ~= before
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:ResetScroll()
	self:Redraw()
end

-- The data changed: one redraw after the burst, only while the view is visible.
function View:Changed()
	if self.refreshTimer or not (self.frame and self.frame:IsVisible()) then return end
	self.refreshTimer = true
	local scheduled = ns.Compat and ns.Compat.After(View.REFRESH_DELAY, function()
		View.refreshTimer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.refreshTimer = nil self:Redraw() end
end

---------------------------------------------------------------------------------------------------------------------
-- The Likes section of the member card
---------------------------------------------------------------------------------------------------------------------
function View.CardSection(e)
	local Likes = ns.Likes
	if not (Likes and type(e) == "table" and e.guid) or e.notInGuild then return nil end
	local lines = {}
	local total = Likes:Total(e.guid)
	lines[1] = { text = L["CARD_LIKES_TOTAL"]:format(total) }
	local newest = total > 0 and Likes:Newest(e.guid) or nil
	if newest then lines[1].prov = { source = "shared", observedAt = newest.time, author = newest.author } end
	local state = Likes:StateOf(e.guid)
	if state == "can" then
		local guid = e.guid
		local armed = View:IsArmed(guid)
		-- a button of the card's top row; armed, it says Confirm and the warning shows under the row
		lines[#lines + 1] = { text = armed and L["CARD_LIKE_CONFIRM"] or L["CARD_LIKE"], action = true, top = "like",
			label = armed and L["CARD_ACT_CONFIRM"] or L["CARD_ACT_LIKE"], icon = "heart",
			note = armed and L["CARD_LIKE_CONFIRM"] or nil, onClick = function() View:LikeClicked(guid) end }
	elseif state == "pending" then
		lines[#lines + 1] = { text = L["CARD_LIKE_PENDING"], muted = true }
	elseif state == "given" then
		lines[#lines + 1] = { text = L["CARD_LIKE_GIVEN"], muted = true }
	end
	return { id = "likes", title = L["CARD_LIKES"], lines = lines }
end

if ns.MemberCard then ns.MemberCard.AddSection("likes", 5, View.CardSection) end

if ns.Shell then
	ns.Shell:RegisterView("reputation", {
		label = L["VIEW_REPUTATION"], order = 30, search = true,
		build = function(f) View:Build(f) end,
		onSearch = function(text) View:SetSearch(text) end,
	})
end

if ns.addon then
	ns.addon.ReputationView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("LIKES_UPDATED", function()
			changed()
			if ns.MemberCard then ns.MemberCard:Refresh() end
			if ns.RosterView and ns.RosterView.model then ns.RosterView.model:Invalidate() end
			if ns.RosterView and ns.RosterView.frame and ns.RosterView.frame:IsVisible() then ns.RosterView:Changed() end
		end)
		ns.Bus:On("LIKE_RESULT", function(guid, result)
			local reason = result == "self" and L["REP_REASON_SELF"] or (result == "target" and L["REP_REASON_TARGET"])
				or (result == "conflict" and L["REP_REASON_CONFLICT"]) or nil
			if reason and ns.addon then
				local e = ns.Roster and ns.Roster:ByGUID(guid)
				ns.addon:Print(L["REP_REFUSED_MSG"]:format(e and (e.short or e.name) or "?", reason))
			end
		end)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("ACCOUNTS_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.armed = "", nil
			View:ResetScroll()
			if View.frame then View:Redraw() end
		end)
	end
end
