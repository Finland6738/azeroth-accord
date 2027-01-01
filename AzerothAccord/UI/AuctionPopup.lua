-- AuctionPopup (UI/AuctionPopup.lua): the progress card of the auction house (M35.8; SPEC-32 §5, §7.5, §11.4, §12, AH-12, AH-13,
-- SPEC-10 Q438 to Q443). Lua 5.1.
--
-- A small card, not modal, at the right edge of the game's auction house window when it is open, over the page otherwise. Two parts,
-- each with its bar and its Cancel: reading the house (AH.Scan), then sharing the scan or receiving another one (AH.Share, AH.Lane).
-- It opens only when the player presses a scan button or "Get it": a board that somebody else asks for never opens it. Closing it
-- stops nothing. The card shows the work and does not decide it: a fight, an instance or a change of guild act on the scan and the
-- lane whether or not it is open, and it says what they did (paused by a fight, stopped by the others). A timer runs only while the
-- card is shown and something counts down.
--
--   Popup:OnScanPress()                        a scan button was pressed and the game was asked (or refused at once)
--   Popup:OnGet(house, ok, why, seconds)       "Get it": what AH.Lane:Get answered
--   Popup:Close()                              the card goes; the work goes on
--   Popup:Cleared()                            "Delete my auction scans": the finished parts go, the card closes when none is left
--   Popup:Fight(on)                            a fight starts or ends
--   Popup:Interrupt("instance"|"guild")        what the card says of them
--   Popup:CancelRead(), Popup:CancelShare()    the two Cancel buttons
--   Popup:Place()                              the auction house window or the page opened or closed
--   Popup.Parts() -> { read = part | nil, share = part | nil }     part = { title, text, fraction, cancel }; plain, tested offline
--   Popup.SendingText(serving) -> text         what AH.Lane:Serving says (the footer of the page too)
-- Switch `auctionhouse` off (SPEC-10 Q453): the card has the reading part only, taken from Data/Prices.lua (ScanState and
-- Subscribe), with no Cancel (Prices has no way to stop a scan); nothing of AH.Scan, AH.Share or AH.Lane is read. With
-- `econ` off too, nothing is registered and nothing is made.
local ADDON_NAME, ns = ...
ns = ns or {}
local Popup = {}
ns.AuctionPopup, ns.modules = Popup, ns.modules or {}
ns.modules.AuctionPopup = Popup

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ceil, max, min = math.ceil, math.max, math.min

Popup.NAME = "AzerothAccordAuctionPopup"
Popup.WIDTH = 300
Popup.TOP = -76            -- under the side tab of the auction house window
Popup.TICK = 1             -- seconds between two drawings while something counts down

local HOUSE_KEY = { alliance = "RECRUIT_ALLIANCE", neutral = "AHP_NEUTRAL", horde = "RECRUIT_HORDE" }
local READING = { waiting = true, reading = true }
local FETCHING = { asking = true, receiving = true, checking = true }
local ENDED = { instance = "AHP_STOP_INSTANCE", guild = "AHP_STOP_GUILD" }
local READ_END = { refused = "AHP_REFUSED", closed = "AHP_CLOSED", cancelled = "AHP_CANCELLED", unknown = "AHP_UNKNOWN",
	failed = "AHP_FAILED" }
local GET_END = { damaged = "AHP_DAMAGED", nobody = "AHP_NOBODY", incomplete = "AHP_INCOMPLETE", old = "AHP_OLDER",
	cancelled = "AHP_GET_CANCELLED", failed = "AHP_GET_FAILED" }
local REFUSED = { none = "AHP_NO_SHARE", have = "AHP_HAVE", instance = "AHP_NOT_INSTANCE", fight = "AHP_NOT_FIGHT",
	held = "AHP_HELD" }
local UNSHARED = { recent = "AHP_ANNOUNCE_LATER", busy = "AHP_ANNOUNCING", newer = "AHP_ANNOUNCE_NEWER",
	realm = "AHP_ANNOUNCE_REALM" }

local run                  -- what the card shows: { read, share, get, refused, served, ... }; nil when the card is closed
local ticking = 0
local fighting = false     -- from the events: the client's lock of combat comes a moment after the first one

local function AH() return ns.AH end
local function enabled() return AH() ~= nil and AH().Enabled() end
local function pricesOn() return ns.Prices ~= nil and ns.Prices.Enabled() end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end

local function who(name)
	local short = name and ns.Compat.SplitName(ns.Compat.WithoutForever(name))
	return short and escape(short) or L["AHP_SOMEONE"]
end

local function inFight() return fighting or ns.Compat.InCombat() end

local function houseName(house) return HOUSE_KEY[house] and L[HOUSE_KEY[house]] or "?" end

---------------------------------------------------------------------------------------------------------------------
-- What the two parts say
---------------------------------------------------------------------------------------------------------------------
local function part(title, text, fraction, cancel)
	return { title = L[title], text = text, fraction = fraction, cancel = cancel or false }
end

-- What waits for the end of a fight says so, in place of what it was doing.
local function paused(title, fraction, cancel) return part(title, L["AHP_PAUSE_FIGHT"], fraction, cancel) end

local function readPart()
	if not run.read then return nil end
	local s = AH().Scan:State()
	local phase = s.phase
	if not phase then return nil end
	if phase == "waiting" then
		local passed = max(0, ns.Compat.Now() - s.since)
		return part("AHP_READ_TITLE", L["AHP_WAITING"]:format(max(0, ceil(s.timeout - passed))), min(1, passed / s.timeout), true)
	elseif phase == "reading" then
		local total = s.total or 0
		return part("AHP_READ_TITLE", L["AHP_ROWS"]:format(s.read or 0, total), total > 0 and (s.read or 0) / total or 0, true)
	elseif phase == "building" then
		if inFight() then return paused("AHP_READ_TITLE", 1) end
		return part("AHP_READ_TITLE", L["AHP_BUILDING"]:format(s.items or 0), 1)
	elseif phase == "done" then
		return part("AHP_READ_TITLE", L["AHP_READ_DONE"]:format(houseName(s.house), s.items or 0, s.rows or 0, s.seconds or 0), 1)
	end
	local ended = phase == "cancelled" and ENDED[s.why]      -- an instance or a change of guild, not the button
	return part("AHP_READ_TITLE", L[ended or READ_END[phase] or "AHP_FAILED"], 0)
end

-- The reading part with the switch `auctionhouse` off: the scan of the shopping list's prices. Opening the auction house
-- again forgets Prices' outcome: the card keeps the one it saw.
local function pricePart()
	local s = ns.Prices:ScanState()
	if s.scanning == "waiting" then
		local passed = max(0, ns.Compat.Now() - s.since)
		return part("AHP_READ_TITLE", L["AHP_WAITING"]:format(max(0, ceil(s.timeout - passed))), min(1, passed / s.timeout))
	elseif s.scanning == "reading" then
		return part("AHP_READ_TITLE", L["AHP_ROWS"]:format(s.read, s.total), s.total > 0 and s.read / s.total or 0)
	end
	run.result = s.result or run.result
	if run.result == "done" then return part("AHP_READ_TITLE", L["SHOP_SCAN_DONE"]:format(s.count), 1) end
	if run.result then return part("AHP_READ_TITLE", L[READ_END[run.result]], 0) end
	return nil
end

function Popup.SendingText(serving)
	local done, total = serving.done or 0, serving.total or 0
	if serving.to > 1 then return L["AHP_SENDING_MANY"]:format(serving.to, done, total) end
	return L["AHP_SENDING"]:format(who(serving.names[1]), done, total)
end

-- Is the newest claim of the house the player's own, of the scan that was just read?
local function announced(house)
	local claim = AH().Share:Newest(house)
	if not claim or not claim.own then return false end
	local mine = AH().Get(ns.Compat.Player.RealmKey(), house, "mine")
	return mine ~= nil and claim.at == mine.at
end

local function sharing()
	local title = "AHP_SHARE_TITLE"
	if run.shareEnded then return part(title, L[ENDED[run.shareEnded]], 0) end
	if run.shareStopped then return part(title, L["AHP_SEND_STOPPED"], 0) end
	local serving = AH().Lane:Serving()
	if serving then
		local total = serving.total or 0
		local fraction = total > 0 and (serving.done or 0) / total or 0
		if inFight() then return paused(title, fraction, true) end
		return part(title, Popup.SendingText(serving), fraction, true)
	end
	local served = AH().Lane:Served() - run.served
	if served > 0 then return part(title, L["AHP_SENT"]:format(served), 1) end
	local s = AH().Scan:State()
	if announced(s.house) then
		return part(title, ns.Locales.Sentences(L["AHP_ANNOUNCED"], L["AHP_WAIT_REQUESTS"]), 0)
	end
	local why = AH().Share:Refused(s.house)
	if not AH().Share.Here() then return part(title, L["AHP_NOT_SHARED"], 0) end
	if why and why ~= "same" then return part(title, L[UNSHARED[why] or "AHP_NOT_SHARED"], 0) end
	if inFight() then return paused(title, 0) end
	return part(title, L["AHP_ANNOUNCING"], 0)
end

local function receiving()
	local title = "AHP_RECV_TITLE"
	if run.getEnded then return part(title, L[ENDED[run.getEnded]], 0) end
	local no = run.refused
	if no then
		if no.why == "wait" then
			local left = max(0, ceil((no.seconds or 0) - (ns.Compat.Now() - no.at)))
			return part(title, L["AHP_ASKED_RECENTLY"]:format(left), 0)
		end
		return part(title, L[REFUSED[no.why] or "AHP_GET_FAILED"], 0)
	end
	local f = AH().Lane:State()
	local phase = f.phase
	if not phase or f.house ~= run.get then return nil end
	local fraction = (f.total or 0) > 0 and (f.got or 0) / f.total or 0
	-- the lane asks nothing and checks nothing in a fight; parts that are on their way still come
	if (phase == "asking" or phase == "checking") and inFight() then return paused(title, fraction, true) end
	if phase == "asking" then
		return part(title, L["AHP_ASKING"], 0, true)
	elseif phase == "receiving" then
		local text
		if f.from and f.left and f.left > 0 then
			text = L["AHP_RECEIVING"]:format(who(f.from), f.got, f.total, ceil(f.left / 60))
		else
			text = L["AHP_GETTING"]:format(f.got, f.total)
		end
		return part(title, text, fraction, true)
	elseif phase == "checking" then
		return part(title, L["AHP_CHECKING"], 1, true)
	elseif phase == "saved" then
		return part(title, L["AHP_SAVED"]:format(houseName(f.house), who(f.name),
			ns.Dates.Age(max(0, ns.Compat.ServerTime() - (f.at or ns.Compat.ServerTime())))), 1)
	elseif phase == "stopped" then
		return part(title, L["AHP_STOP_INSTANCE"], fraction)
	end
	return part(title, L[GET_END[phase] or "AHP_GET_FAILED"], fraction)
end

local function fetching()
	if not run.get or run.refused or run.getEnded then return false end
	local f = AH().Lane:State()
	return f.house == run.get and FETCHING[f.phase] or false
end

local function shareKind()
	if run.get then return "get" end
	if run.read and AH().Scan:State().phase == "done" then return "share" end
	return nil
end

function Popup.Parts()
	local out = {}
	if not run then return out end
	if not enabled() then
		out.read = pricePart()
		return out
	end
	out.read = readPart()
	local kind = shareKind()
	if kind == "get" then out.share = receiving() elseif kind == "share" then out.share = sharing() end
	return out
end

-- Something on the card changes with time alone.
local function counting()
	if not enabled() then return ns.Prices:ScanState().scanning == "waiting" end
	if run.read and AH().Scan:State().phase == "waiting" then return true end
	if run.refused and run.refused.why == "wait" then
		return ns.Compat.Now() - run.refused.at < (run.refused.seconds or 0)
	end
	return fetching()
end

---------------------------------------------------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------------------------------------------------
local function shown() return Popup.card ~= nil and Popup.card:IsShown() and run ~= nil end

local function host()
	if not (ns.Prices and ns.Prices.state and ns.Prices.state.open) then return nil end
	local frame = ns.Compat.Resolve("AuctionHouseFrame") or ns.Compat.Resolve("AuctionFrame")
	return type(frame) == "table" and frame.IsShown and frame:IsShown() and frame or nil
end

function Popup:Place()
	local card = self.card
	if not card then return end
	local window = host()
	local view = ns.AuctionHouseView and ns.AuctionHouseView.frame
	card:ClearAllPoints()
	if window then
		card:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, Popup.TOP)
	elseif view and view:IsVisible() then
		card:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -8, 26)
	else
		card:SetPoint("RIGHT", UIParent, "RIGHT", -40, 0)
	end
end

local function buildPart(card, onCancel)
	local p = CreateFrame("Frame", nil, card)
	p:SetWidth(Popup.WIDTH - 24)
	p.title = Widgets.Text(p, "Small", "text-2", "LEFT")
	p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.title:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.text = Widgets.Text(p, "Small", "text-1", "LEFT")
	p.text:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -20)
	p.text:SetWidth(Popup.WIDTH - 24)
	p.text:SetWordWrap(true)
	p.bar = Widgets.ThinBar(p, { width = Popup.WIDTH - 24 })
	p.cancel = Widgets.Button(p, { text = L["SHOP_CANCEL"], style = "text", dense = true, onClick = onCancel })
	return p
end

-- Lays one part out and gives its height.
local function drawPart(p, data)
	p:SetShown(data ~= nil)
	if not data then return 0 end
	p.title:SetText(data.title)
	p.text:SetText(data.text)
	local y = 20 + max(14, ceil(p.text:GetStringHeight() or 0)) + 6
	p.bar:ClearAllPoints()
	p.bar:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.bar:SetFraction(data.fraction)
	y = y + 4
	p.cancel:SetShown(data.cancel)
	if data.cancel then
		p.cancel:ClearAllPoints()
		p.cancel:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -(y + 4))
		y = y + 4 + p.cancel:GetHeight()
	end
	p:SetHeight(y)
	return y
end

local function build()
	if Popup.card then return Popup.card end
	local card = CreateFrame("Frame", Popup.NAME, UIParent)
	card:SetFrameStrata("DIALOG")
	card:SetClampedToScreen(true)
	card:EnableMouse(true)
	card:SetWidth(Popup.WIDTH)
	card.parts = Theme.Panel(card, { radius = "extra-small", fill = "surface-2", border = false, shadow = true })
	card.head = Widgets.Text(card, "Small", "text-1", "LEFT")
	card.head:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
	card.head:SetText(L["VIEW_AUCTIONHOUSE"])
	card.close = Widgets.IconButton(card, { icon = "cross", size = 24, tooltip = { L["SHOP_CLOSE"] },
		onClick = function() Popup:Close() end })
	card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -6, -6)
	card.read = buildPart(card, function() Popup:CancelRead() end)
	card.share = buildPart(card, function() Popup:CancelShare() end)
	-- hidden by its own close or by Esc, not with the whole interface: the card is over, the work is not
	card:SetScript("OnHide", function(self) if not self:IsShown() then run, ticking = nil, ticking + 1 end end)
	card:Hide()
	Widgets.CloseOnEscape(Popup.NAME)
	Popup.card = card
	return card
end

local function tick(mine)
	if mine ~= ticking or not shown() then return end
	Popup.timer = false
	Popup:Refresh()
end

function Popup:Refresh()
	if not shown() then return end
	local card, parts = self.card, Popup.Parts()
	local y = 36
	local h = drawPart(card.read, parts.read)
	if h > 0 then
		card.read:ClearAllPoints()
		card.read:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -y)
		y = y + h + 12
	end
	h = drawPart(card.share, parts.share)
	if h > 0 then
		card.share:ClearAllPoints()
		card.share:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -y)
		y = y + h + 12
	end
	card:SetHeight(y)
	if counting() and not self.timer then
		self.timer = true
		local mine = ticking
		ns.Compat.After(Popup.TICK, function() tick(mine) end)
	end
end

local function open(new)
	local card = build()
	ticking, Popup.timer = ticking + 1, false
	run = new
	Popup:Place()
	card:Show()
	Widgets.HoldEscape(card, Popup.NAME)
	Popup:Refresh()
end

function Popup:OnScanPress()
	if not enabled() then
		if pricesOn() then open({ read = true }) end
		return
	end
	-- a board that is being fetched stays on the card
	local get = shown() and fetching() and run.get or nil
	if not get then
		local f = AH().Lane:State()
		get = FETCHING[f.phase] and f.house or nil
	end
	open({ read = true, get = get, served = AH().Lane:Served() })
end

function Popup:OnGet(house, ok, why, seconds)
	if not enabled() then return end
	local new = { get = house, served = AH().Lane:Served() }
	if shown() then new.read = run.read end
	if not ok then
		local f = AH().Lane:State()
		if why == "busy" and FETCHING[f.phase] then
			new.get = f.house
		else
			new.refused = { why = why, seconds = seconds, at = ns.Compat.Now() }
		end
	end
	open(new)
end

function Popup:Close()
	if self.card then self.card:Hide() end
	run, ticking, self.timer = nil, ticking + 1, false
end

-- The scans were deleted: what the card says of a finished one is gone with it. What still runs stays on the card.
function Popup:Cleared()
	if not shown() then return end
	local phase = run.read and AH().Scan:State().phase
	if not (phase and (READING[phase] or phase == "building")) then run.read = nil end
	if run.get and not fetching() then run.get, run.refused, run.getEnded = nil, nil, nil end
	if not run.read and not run.get then return self:Close() end
	self:Refresh()
end

---------------------------------------------------------------------------------------------------------------------
-- Cancel, and what ends it
---------------------------------------------------------------------------------------------------------------------
function Popup:CancelRead()
	if not shown() then return false end
	local ok = AH().Scan:Cancel()
	self:Refresh()
	return ok
end

function Popup:CancelShare()
	if not shown() then return false end
	local ok = false
	if run.get then
		ok = AH().Lane:Cancel()
	elseif AH().Lane:StopServing() then
		run.shareStopped, ok = true, true
	end
	self:Refresh()
	return ok
end

function Popup:Fight(on)
	fighting = on and true or false
	self:Refresh()
end

-- The scan and the lane end their own work (Scan.lua, Lane.lua), with the card open or closed: here only what the card says.
function Popup:Interrupt(why)
	if not shown() or not ENDED[why] then return end
	if why == "guild" then
		-- the lane has forgotten the fetch, or is about to
		if run.get and not run.refused and (fetching() or not AH().Lane:State().phase) then run.getEnded = why end
		local phase = run.read and AH().Scan:State().phase
		if phase == "done" or phase == "building" then run.shareEnded = why end
	elseif shareKind() == "share" and AH().Lane:Serving() then
		run.shareEnded = why             -- the lane ends what is being sent; an announced scan stays
	end
	self:Refresh()
end

local function progress() Popup:Refresh() end

-- Prices:Subscribe, not PRICES_SCAN: a redraw for each batch of rows, and no page is redrawn with it.
local REDRAW = { batch = true, done = true, refused = true, closed = true }
local function priced(what)
	if REDRAW[what] then Popup:Refresh() end
end

if ns.addon and ns.OnEnable then
	ns.OnEnable(function()
		local full = enabled()
		if not (full or pricesOn()) or not ns.Bus then return end
		ns.addon.AuctionPopup = Popup
		ns.EmbedEvents(Popup)
		local function register(event, fn) pcall(Popup.RegisterEvent, Popup, event, fn) end
		register("AUCTION_HOUSE_SHOW", function() Popup:Place() end)
		register("AUCTION_HOUSE_CLOSED", function() Popup:Place() Popup:Refresh() end)
		if not full then return ns.Prices:Subscribe(priced) end
		register("PLAYER_REGEN_DISABLED", function() Popup:Fight(true) end)
		register("PLAYER_REGEN_ENABLED", function() Popup:Fight(false) end)
		register("PLAYER_ENTERING_WORLD", function()
			if (ns.Compat.InInstance()) then Popup:Interrupt("instance") end
		end)
		ns.Bus:On("AH_SCAN", progress)
		ns.Bus:On("AH_CLAIMS", progress)
		ns.Bus:On("AH_LANE", progress)
		ns.Bus:On("AH_CLEARED", function() Popup:Cleared() end)
		ns.Bus:On("GUILD_CHANGED", function() Popup:Interrupt("guild") end)
	end)
end
