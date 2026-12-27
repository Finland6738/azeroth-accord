-- ReleaseNewsWindow: the window of the news of a release (issue #753, SPEC-04 §11, docs/specs/ui-style.md §9.20). Lua 5.1.
-- A Widgets.Dialog, 640 wide, over the game's veil: the name of the addon and the release, "What is new", a cross, up to five
-- pieces of news on a page (an icon, a title, a line and, when the news is about a page of Accord, an icon that opens it)
-- and, under them, one dot per release and the arrows. The addon's logo is behind the text at 10 % (the texture
-- logo_news_256, made by tools/make_media.py), clipped by the card and taking no click. Every control is an icon with a
-- tooltip. One page for each release; Esc and the cross close it; no key is taken. The data is Data/ReleaseNews.lua.
--
-- It opens by itself once for each version and account (Updates:WhatsNew asks, :Request waits): never in combat, in an
-- instance, a battleground or an arena, in the quiet hours, over another window of Accord (the window, a dialog, the
-- Welcome card) or over a window of the game that is for dealing. If something is in the way it tries again every RETRY
-- seconds, RETRIES times, then leaves it for the next login. It is marked seen when it opens. By hand it opens from the
-- Info page (UI/About.lua), with every kept release, whatever was seen.
--
--   View:Request(releases)   waits for a quiet moment and opens on `releases` (newest first). False when it was asked
--                            already in this session or the notices are off.
--   View:OpenAll(page)       opens now with every kept release, on page `page` (1); the Info page's button and rows
--   View:Close() / :IsShown()
--   View.Busy()              why it must not open now ("combat", "instance", "hours", "window", "dialog", "game") or nil
--   View:ShowPage(n)         page n of the releases on the screen
-- Opening it costs one frame, once per update; nothing runs while it is closed.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ReleaseNewsWindow, ns.modules = View, ns.modules or {}
ns.modules.ReleaseNewsWindow = View
if ns.addon then ns.addon.ReleaseNewsWindow = View end   -- also reachable from tests

local L, Widgets, Theme, Assets = ns.L, ns.Widgets, ns.Theme, ns.Assets
local ipairs, max, floor = ipairs, math.max, math.floor

View.NAME = "AzerothAccordNewsWindow"
View.WIDTH, View.PAD = 640, 24
View.HEAD = 80               -- the card's top to its first piece: the name, the title and the space under them
View.ROW_MIN, View.ROW_PAD = 68, 9
View.BADGE, View.BADGE_ICON = 44, 22
View.OPEN_SIZE = 32
View.TEXT_X = 60             -- the title and the line start after the badge and the space beside it
View.FOOT, View.FOOT_GAP = 44, 20
View.LOGO, View.LOGO_ALPHA = 540, 0.10   -- the circle behind the text: diameter in points, opacity (the same in the three themes)
View.RETRY, View.RETRIES = 5, 10          -- seconds, times: then it waits for the next login
-- the windows of the game that are for dealing with something (SPEC-04 §11.3): the map, mail, trade, a merchant, the bank, the
-- auction house, a conversation and a quest
View.GAME_WINDOWS = { "WorldMapFrame", "MailFrame", "TradeFrame", "MerchantFrame", "BankFrame", "GuildBankFrame",
	"AuctionHouseFrame", "AuctionFrame", "GossipFrame", "QuestFrame" }

local asked = false      -- in this session: Updates:WhatsNew asks every minute, the window is asked for once

---------------------------------------------------------------------------------------------------------------------
-- When it may open
---------------------------------------------------------------------------------------------------------------------
-- Why the window must not open now, or nil. What holds notices (combat, an instance, the quiet hours) holds this too.
function View.Busy()
	local N, C = ns.Notify, ns.Compat
	if C.InCombat() then return "combat" end
	local inside, kind = C.InInstance()
	if inside and N.INSTANCES[kind] then return "instance" end
	local held = N:Holding()
	if held then return held end
	if ns.Shell and ns.Shell:IsShown() then return "window" end
	for _, h in ipairs(Widgets.escHolds) do   -- a dialog of Accord holds Esc while it is open
		if h.frame ~= View.frame and h.frame.IsVisible and h.frame:IsVisible() then return "dialog" end
	end
	for _, name in ipairs(View.GAME_WINDOWS) do
		local frame = C.Resolve(name)
		if type(frame) == "table" and frame.IsShown and frame:IsShown() == true then return "game" end
	end
	return nil
end

-- Waits for a quiet moment (Notify:WhenFree), then tries to open: every RETRY seconds, RETRIES times. Once per session.
function View:Request(releases)
	if asked or type(releases) ~= "table" or #releases == 0 or not ns.Notify then return false end
	asked = true
	local retries = 0
	local function try()
		local C, U = ns.Config, ns.Updates
		if not (ns.Notify.Enabled() and C and U) then return end
		if (ns.Demo and ns.Demo:IsActive()) or (U.Number(C:Get("account.seenVersion")) or 0) >= (U.Running() or 0) then return end
		if self:IsShown() then   -- opened by hand while it waited
			U:MarkSeen()
			return
		end
		if View.Busy() then
			if retries >= View.RETRIES then return end   -- the next login
			retries = retries + 1
			ns.Compat.After(View.RETRY, try)
			return
		end
		U:MarkSeen()   -- when it opens: a /reload or an Esc never shows it twice
		self:Show(releases, 1)
	end
	if not ns.Notify:WhenFree(try) then
		asked = false
		return false
	end
	return true
end

-- Opens now with every release the addon keeps (the Info page): whatever was seen, over whatever is open.
function View:OpenAll(page)
	local releases = ns.ReleaseNews and ns.ReleaseNews.Releases() or {}
	if #releases == 0 then return false end
	self:Show(releases, page or 1)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------------------------------
-- A round control: a circle of `fill` (none: the icon alone), the icon in `ink` over it, a state layer, a tooltip.
-- opts: icon, size, fill, ink, flip (the icon mirrored), tooltip (text), anchor (the tooltip's), onClick.
local function roundButton(parent, opts)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(opts.size, opts.size)
	b.back = b:CreateTexture(nil, "BACKGROUND")
	b.back:SetTexture(Assets.textures.circle.path)
	b.back:SetAllPoints(b)
	b.over = Widgets.TrackState(b, Widgets.StateLayer(b, opts.ink, { shape = "circle", layer = "ARTWORK" }))
	b.icon = Widgets.Icon(b, nil, 22, opts.ink, "OVERLAY")
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.glyph, b.flip = opts.icon, opts.flip
	b.fillToken = opts.fill
	if opts.fill then Theme.Tint(b.back, opts.fill) else b.back:Hide() end
	local l, r, t, bottom = Assets.IconCoords(opts.icon)
	if l then b.icon:SetTexCoord(opts.flip and r or l, opts.flip and l or r, t, bottom) end
	if opts.onClick then b:SetScript("OnClick", opts.onClick) end
	Widgets.Tooltip.Attach(b, opts.tooltip, opts.anchor or "TOP")
	-- the arrow back on the first page: no circle, dimmed, nothing to click
	function b:SetDim(dim)
		self:SetEnabled(not dim)
		self.back:SetShown(not dim and self.fillToken ~= nil)
		Theme.Tint(self.icon, dim and "text-3" or self.inkToken)
	end
	b.inkToken = opts.ink
	return b
end

local function buildRow(card)
	local W = View.WIDTH - 2 * View.PAD
	local row = CreateFrame("Frame", nil, card)
	row:SetWidth(W)
	row.badge = row:CreateTexture(nil, "BACKGROUND")
	row.badge:SetTexture(Assets.textures.circle.path)
	row.badge:SetSize(View.BADGE, View.BADGE)
	row.badge:SetPoint("LEFT", row, "LEFT", 0, 0)
	Theme.Tint(row.badge, "secondary-container")
	row.icon = Widgets.Icon(row, nil, View.BADGE_ICON, "accent-text", "ARTWORK")
	row.icon:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
	local textWidth = W - View.TEXT_X - View.OPEN_SIZE - 16
	row.title = Widgets.Text(row, "title-medium", "text-1", "LEFT")
	row.title:SetWidth(textWidth)
	row.title:SetWordWrap(false)
	row.text = Widgets.Text(row, "Body", "text-2", "LEFT")
	row.text:SetWidth(textWidth)
	row.text:SetWordWrap(true)
	row.open = Widgets.IconButton(row, { icon = "open_in_new", dense = true, ink = "text-2" })
	row.open:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.open:SetScript("OnClick", function()
		local key = row.target
		if not key then return end
		View:Close()
		if ns.Shell then ns.Shell:OpenView(key) end
	end)
	Widgets.Tooltip.Attach(row.open, function() return row.tip end, "LEFT")
	row.line = Widgets.Divider(row, "BORDER")
	row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	return row
end

local function build()
	local d = Widgets.Dialog(UIParent, View.NAME, { width = View.WIDTH, height = 540 })
	local card, PAD = d.card, View.PAD
	-- the logo: a circle behind everything, clipped by the card, that takes no click
	d.clip = CreateFrame("Frame", nil, card)
	d.clip:SetAllPoints(card)
	if d.clip.SetClipsChildren then d.clip:SetClipsChildren(true) end
	d.logo = d.clip:CreateTexture(nil, "BACKGROUND")
	d.logo:SetTexture(Assets.logos.logo_news_256.path)
	d.logo:SetSize(View.LOGO, View.LOGO)
	d.logo:SetPoint("CENTER", card, "CENTER", 0, 0)
	d.logo:SetAlpha(View.LOGO_ALPHA)

	d.eyebrow = Widgets.Text(card, "Eyebrow", "accent-text", "LEFT")
	d.eyebrow:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
	d.heading = Widgets.Text(card, "title-large", "text-1", "LEFT")
	d.heading:SetPoint("TOPLEFT", d.eyebrow, "BOTTOMLEFT", 0, -8)
	d.heading:SetText(L["ABOUT_WHATSNEW"])
	d.close = Widgets.IconButton(card, { icon = "cross", size = 36, tooltip = L["RN_CLOSE"], onClick = function() View:Close() end })
	d.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -16)

	d.rows = {}
	for i = 1, ns.ReleaseNews.MAX_ITEMS do d.rows[i] = buildRow(card) end

	d.foot = CreateFrame("Frame", nil, card)
	d.foot:SetHeight(View.FOOT)
	d.foot:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", PAD, PAD)
	d.foot:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, PAD)
	d.dots = {}
	for i = 1, ns.ReleaseNews.KEEP do
		local dot = Widgets.Icon(d.foot, "fiber_manual_record", 10, "text-3", "ARTWORK")
		Assets.SetIcon(dot, "fiber_manual_record", true)
		if i == 1 then dot:SetPoint("LEFT", d.foot, "LEFT", 0, 0) else dot:SetPoint("LEFT", d.dots[i - 1], "RIGHT", 4, 0) end
		d.dots[i] = dot
	end
	d.done = roundButton(d.foot, { icon = "check", size = 44, fill = "accent", ink = "on-accent", tooltip = L["RN_DONE"],
		onClick = function() View:Close() end })
	d.done:SetPoint("RIGHT", d.foot, "RIGHT", 0, 0)
	d.next = roundButton(d.foot, { icon = "chevron_right", size = 40, fill = "secondary-container", ink = "text-1",
		tooltip = L["RN_NEXT"], onClick = function() View:ShowPage((View.frame.page or 1) + 1) end })
	d.next:SetPoint("RIGHT", d.foot, "RIGHT", 0, 0)
	d.prev = roundButton(d.foot, { icon = "chevron_right", flip = true, size = 40, fill = "secondary-container", ink = "text-1",
		tooltip = L["RN_BACK"], onClick = function() View:ShowPage((View.frame.page or 1) - 1) end })
	return d
end

-- Puts the pieces of `release` on the rows and places them under the head; returns the height they take.
local function fillRows(f, release)
	local items, pad, y = release.items, View.ROW_PAD, 0
	for i, row in ipairs(f.rows) do
		local item = items[i]
		if not item then
			row:Hide()
		else
			Assets.SetIcon(row.icon, item.icon, true)
			row.title:SetText(L[item.title])
			row.text:SetText(L[item.text])
			local th, xh = row.title:GetStringHeight() or 0, row.text:GetStringHeight() or 0
			local content = th + 2 + xh
			local h = max(View.ROW_MIN, content + 2 * pad)
			row:SetHeight(h)
			row.title:ClearAllPoints()
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", View.TEXT_X, -floor((h - content) / 2))
			row.text:ClearAllPoints()
			row.text:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.PAD, -(View.HEAD + y))
			row.line:SetShown(items[i + 1] ~= nil)
			row.target = nil
			if item.open and ns.Shell and ns.Shell:IsPageKey(item.open) then
				row.target = item.open
				row.tip = L["RN_OPEN"]:format(item.name and L[item.name] or item.open)
			end
			row.open:SetShown(row.target ~= nil)
			row:Show()
			y = y + h
		end
	end
	return y
end

-- Page `n` of the releases on the screen: its pieces, the dots, the arrows.
function View:ShowPage(n)
	local f = self.frame
	if not (f and f.releases) then return false end
	local count = #f.releases
	n = max(1, math.min(count, n or 1))
	f.page = n
	local release = f.releases[n]
	f.eyebrow:SetText(L["ADDON_TITLE"]:upper() .. " · " .. release.version)
	fillRows(f, release)
	for i, dot in ipairs(f.dots) do
		dot:SetShown(count > 1 and i <= count)
		local on = i == n
		dot:SetSize(on and 12 or 10, on and 12 or 10)
		Theme.Tint(dot, on and "accent-text" or "text-3")
	end
	local last = n == count
	f.done:SetShown(last)
	f.next:SetShown(count > 1 and not last)
	f.prev:SetShown(count > 1)
	f.prev:SetDim(n == 1)
	f.prev:ClearAllPoints()
	f.prev:SetPoint("RIGHT", f.foot, "RIGHT", -((last and 44 or 40) + 8), 0)
	return true
end

-- Opens on `releases` (newest first), at page `page`. The card is as tall as its tallest page, so it does not move.
function View:Show(releases, page)
	local f = self.frame
	if not f then
		f = build()
		self.frame = f
	end
	f.releases = releases
	local tallest = 0
	for _, release in ipairs(releases) do tallest = max(tallest, fillRows(f, release)) end
	f.card:SetHeight(View.HEAD + tallest + View.FOOT_GAP + View.FOOT + View.PAD)
	self:ShowPage(page or 1)
	f:Open()
	return f
end

function View:Close() if self.frame then self.frame:Hide() end end
function View:IsShown() return self.frame ~= nil and self.frame:IsShown() end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("releasenews", function(releases)
	return ns.ReleaseNewsWindow ~= nil and ns.ReleaseNewsWindow:Request(releases) or false
end)
