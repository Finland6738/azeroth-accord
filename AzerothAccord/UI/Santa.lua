-- SantaView: the "Secret Santa" page of the Community destination and the New event window (M15.5; SPEC-19 §7.7;
-- ui-style §9.11). Lua 5.1.
-- One card for the guild's event: its title, organizer, dates, note and how many joined. A member joins with a wish
-- (Join is the one filled button) or leaves before the last day; the line under it says whether the organizer has its
-- key. After the draw a participant reads "You give a present to Bob" and Bob's wish, and may tick Mark as sent (on this
-- computer only); nobody else's pair is ever shown. The organizer sees the participants and whether their keys arrived,
-- Draw (with Confirm: the draw is done once and cannot be repeated; no Draw again), Edit and Cancel event (with
-- Confirm); after the draw only the number of pairs. Officers make an event with New event. Accord sends no present.
--   View.DatesText(row), View.ErrorText(why)
--   View:Join(wish), View:Leave(), View:Press(action), View:Mark(on), View:OpenNew(), View:OpenEdit(), View:Save(),
--   View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.SantaView, ns.modules = View, ns.modules or {}
ns.modules.SantaView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, floor, max, min = ipairs, tostring, math.floor, math.max, math.min
local concat = table.concat

View.PAD = 16
View.WIDTH = 560
View.LIST_SHOWN = 12
View.DIALOG_WIDTH, View.DIALOG_HEIGHT = 480, 440

View.armed = nil            -- "draw" or "cancel" while it waits for its Confirm
View.editing = false        -- the window edits the event instead of making one

local function S() return ns.Santa end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.DatesText(row)
	return L["SANTA_DATES"]:format(ns.Orders.DayText(row.join), ns.Orders.DayText(row.gift))
end

local ERRORS = { off = "SANTA_ERR_OFF", authority = "SANTA_ERR_AUTHORITY", guild = "NOT_IN_GUILD", demo = "SANTA_ERR_DEMO",
	title = "SANTA_ERR_TITLE", note = "SANTA_ERR_NOTE", join = "SANTA_ERR_JOIN", gift = "SANTA_ERR_GIFT",
	busy = "SANTA_ERR_BUSY", cooldown = "SANTA_ERR_COOLDOWN", missing = "SANTA_ERR_MISSING", closed = "SANTA_ERR_CLOSED",
	alt = "SANTA_ERR_ALT", joined = "SANTA_ERR_JOINED", wish = "SANTA_ERR_WISH", drawn = "SANTA_ERR_DRAWN",
	early = "SANTA_ERR_EARLY", few = "SANTA_ERR_FEW", many = "SANTA_ERR_MANY", secret = "SANTA_ERR_SECRET",
	rate = "SANTA_ERR_RATE", accounts = "SANTA_ERR_ACCOUNTS" }

function View.ErrorText(why)
	local M = S()
	local text = L[ERRORS[why] or "SANTA_ERR_OTHER"]
	local limits = { title = M.TITLE_MAX, note = M.NOTE_MAX, wish = M.WISH_MAX, join = M.JOIN_DAYS, gift = M.GIFT_DAYS,
		few = M.MIN, many = M.MAX, cooldown = M.COOLDOWN / 86400 }
	if limits[why] then return text:format(limits[why]) end
	return text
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

local function result(ok, why)
	View.error = not ok and View.ErrorText(why) or nil
	View.armed = nil
	View:Redraw()
	if ok then return ok end
	return nil, why
end

function View:Join(wish)
	local row = S():Event()
	if not row then return result(nil, "missing") end
	wish = wish or (self.frame and self.frame.card.wish:GetText()) or ""
	return result(S():Join(row.id, wish))
end

function View:Leave()
	local row = S():Event()
	if not row then return result(nil, "missing") end
	return result(S():Leave(row.id))
end

function View:Mark(on)
	local row = S():Event()
	if not row then return result(nil, "missing") end
	return result(S():MarkSent(row.id, on))
end

-- Draw and Cancel event: the first click arms, the second does it.
function View:Press(action)
	local row = S():Event()
	if not row then return result(nil, "missing") end
	if self.armed ~= action then
		if action == "draw" then
			local preview, why = S():DrawPreview(row.id)
			if not preview then return result(nil, why) end
			self.preview = preview
		end
		self.armed, self.error = action, nil
		self:Redraw()
		return "armed"
	end
	if action == "draw" then return result(S():Draw(row.id)) end
	return result(S():Cancel(row.id))
end

function View:Open()
	if not (S() and S().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("santa") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function View.build(f)
	View.frame = f
	local P = View.PAD
	f.new = Widgets.Button(f, { icon = ns.Assets.ActionIcon("SANTA_NEW"), text = L["SANTA_NEW"], style = "tonal", dense = true, onClick = function() View:OpenNew() end })
	f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	local c = Widgets.Card(f, { fill = "surface-1" })
	c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -48)
	c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 40)
	f.card = c
	c.title = Widgets.Text(c, "H1", "text-1", "LEFT")
	c.title:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P)
	c.title:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.title:SetWordWrap(false)
	c.meta = Widgets.Text(c, "Small", "text-2", "LEFT")
	c.meta:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 24)
	c.meta:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.body = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.body:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 48)
	c.body:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.body:SetJustifyV("TOP")
	c.body:SetWordWrap(true)
	c.main = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.main:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 120)
	c.main:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.main:SetJustifyV("TOP")
	c.main:SetWordWrap(true)
	c.wish = Widgets.EditBox(c, { width = 280, dense = true, maxLetters = S().WISH_MAX, placeholder = L["SANTA_WISH_HINT"],
		onEnter = function() View:Join() end })
	c.wish:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", P, P)
	local function button(key, style, onClick)
		return Widgets.Button(c, { icon = ns.Assets.ActionIcon(key), text = L[key], style = style, dense = true, onClick = onClick })
	end
	c.join = button("SANTA_JOIN", "filled", function() View:Join() end)
	c.join:SetPoint("LEFT", c.wish, "RIGHT", 8, 0)
	c.leave = button("SANTA_LEAVE", "text", function() View:Leave() end)
	c.leave:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", P - 12, P)
	c.mark = button("SANTA_MARK", "tonal", function() View:Mark(not (S():Event() or {}).marked) end)
	c.mark:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", P, P)
	c.draw = button("SANTA_DRAW", "tonal", function() View:Press("draw") end)
	c.draw:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -P, P)
	c.cancel = button("SANTA_CANCEL", "text", function() View:Press("cancel") end)
	c.cancel:SetPoint("RIGHT", c.draw, "LEFT", -8, 0)
	c.edit = button("SANTA_EDIT", "text", function() View:OpenEdit() end)
	c.edit:SetPoint("RIGHT", c.cancel, "LEFT", -8, 0)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("celebration"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -96)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 8)
	f.status:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.status:SetWordWrap(true)
end

local function participantsText(row)
	local list = S():Participants(row.id)
	local names = {}
	for i = 1, min(#list, View.LIST_SHOWN) do
		local p = list[i]
		local state = p.alt and L["SANTA_KEY_ALT"] or (p.key and L["SANTA_KEY_RECEIVED"] or L["SANTA_KEY_WAITING"])
		names[i] = ("%s (%s)"):format(escape(p.name), state)
	end
	local text = L["SANTA_PARTICIPANTS"]:format(#list) .. (#names > 0 and ("\n" .. concat(names, ", ")) or "")
	if #list > View.LIST_SHOWN then text = text .. " " .. L["SANTA_MORE"]:format(#list - View.LIST_SHOWN) end
	return text
end

local function mainText(row)
	if row.state == "cancelled" then return L["SANTA_CANCELLED"], "text-2" end
	if row.recipient then
		local text = L["SANTA_YOU_GIVE"]:format(escape(row.recipient.name))
		text = text .. "\n" .. (row.recipient.wish and L["SANTA_THEIR_WISH"]:format(escape(row.recipient.wish))
			or L["SANTA_NO_WISH"])
		if row.marked then text = text .. "\n" .. L["SANTA_MARKED"] end
		return text .. "\n" .. L["SANTA_BY_HAND"], "text-1"
	end
	if row.drawn then
		if row.organizer then return L["SANTA_DRAWN_ORGANIZER"]:format(row.k), "text-1" end
		return L[row.joined and "SANTA_DRAWN_WAIT" or "SANTA_DRAWN"]:format(row.k), "text-2"
	end
	if View.armed == "draw" and View.preview then
		local text = L["SANTA_ASK_DRAW"]:format(View.preview.count)
		if #View.preview.missing > 0 then
			local names = {}
			for i, n in ipairs(View.preview.missing) do names[i] = escape(n) end
			text = text .. "\n" .. L["SANTA_LEFT_OUT"]:format(concat(names, ", "))
		end
		return text, "warn"
	end
	if View.armed == "cancel" then return L["SANTA_ASK_CANCEL"], "warn" end
	if row.organizer then return participantsText(row), "text-1" end
	if row.extra then return L["SANTA_ALT_LEFT_OUT"], "warn" end
	if row.alt then return L["SANTA_ALT_JOINED"], "text-2" end
	if row.joined then
		return L["SANTA_JOINED"] .. "\n" .. L[row.keyState == "received" and "SANTA_KEY_OK" or "SANTA_KEY_WAIT"]
			:format(escape(row.organizerName)), "text-1"
	end
	if row.joining then return L["SANTA_INVITE"], "text-2" end
	return L["SANTA_CLOSED_JOIN"], "text-2"
end

function View.refresh(f)
	local row = S():Event()
	View.row = row
	local c = f.card
	f.new:SetShown(officer() and row == nil)
	f.empty:SetShown(row == nil)
	f.emptyIcon:SetShown(row == nil)
	c:SetShown(row ~= nil)
	if not row then
		f.empty:SetText(L[officer() and "SANTA_EMPTY_OFFICER" or "SANTA_EMPTY"])
		f.new:ClearAllPoints()
		f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
		say(f.status, View.error or L["SANTA_NOTE"], View.error and "err" or "text-3")
		View.drawn = (View.drawn or 0) + 1
		return
	end
	say(c.title, escape(row.title), "text-1")
	say(c.meta, L["SANTA_META"]:format(escape(row.organizerName), View.DatesText(row), row.count), "text-2")
	say(c.body, row.note ~= "" and escape(row.note) or L["SANTA_NO_NOTE"], row.note ~= "" and "text-1" or "text-3")
	local text, token = mainText(row)
	say(c.main, text, token)
	c.wish:SetShown(row.canJoin)
	c.join:SetShown(row.canJoin)
	c.leave:SetShown(row.canLeave and not row.organizer)
	c.mark:SetShown(row.recipient ~= nil)
	c.mark:SetLabel(L[row.marked and "SANTA_UNMARK" or "SANTA_MARK"])
	c.draw:SetShown(row.canDraw)
	c.draw:SetLabel(View.armed == "draw" and L["ORD_CONFIRM"] or L["SANTA_DRAW"])
	c.cancel:SetShown(row.canCancel)
	c.cancel:SetLabel(View.armed == "cancel" and L["ORD_CONFIRM"] or L["SANTA_CANCEL"])
	c.edit:SetShown(row.canEdit)
	-- the organizer who also joins leaves from the same place as everybody
	if row.organizer and row.canLeave then c.leave:Show() end
	say(f.status, View.error or L["SANTA_NOTE"], View.error and "err" or "text-3")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("santa", { label = L["VIEW_SANTA"], order = 61, dest = "community",
		-- with the feature on, while an event is there or for officers (SPEC-19 §2.4)
		visible = function() return S() ~= nil and S().Enabled() and (officer() or S():Event() ~= nil) end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.error, View.armed = nil, nil end)
			View.refresh(f)
		end })
end

---------------------------------------------------------------------------------------------------------------------
-- The New event window (also Edit event)
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordSantaDialog", { width = w, height = View.DIALOG_HEIGHT })
	local card = d.card
	d:SetTitle("")
	local function label(text, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		fs:SetText(text)
		return fs
	end
	local function box(y, width, letters)
		local e = Widgets.EditBox(card, { width = width, dense = true, maxLetters = letters })
		e:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		return e
	end
	label(L["SANTA_FIELD_TITLE"], 60)
	d.titleBox = box(78, w - 48, S().TITLE_MAX)
	label(L["SANTA_FIELD_NOTE"], 122)
	d.note = box(140, w - 48, S().NOTE_MAX)
	d.joinLabel = label(L["SANTA_FIELD_JOIN"], 184)
	d.join = box(202, 160, 10)
	d.giftLabel = label(L["SANTA_FIELD_GIFT"], 246)
	d.gift = box(264, 160, 10)
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SANTA_SAVE"), text = L["SANTA_SAVE"], style = "filled", onClick = function() View:Save() end })
	d.cancel = Widgets.Button(card, { text = L["SANTA_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.titleBox, d.note, d.join, d.gift }, d.ok)
	return d
end

local function open(self, row)
	if not (S() and S().Enabled() and officer()) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	self.editing = row ~= nil
	d.title:SetText(L[row and "SANTA_EDIT_TITLE" or "SANTA_NEW_TITLE"])
	d.titleBox:SetText(row and row.title or "")
	d.note:SetText(row and row.note or "")
	local today = ns.Timeline.DayOf(ns.Compat.ServerTime())
	local function later(days) return ns.Timeline.DayOf(ns.Compat.ServerTime() + days * 86400) end
	d.join:SetText(ns.Dates.IsoDay(row and row.join or later(14)))
	d.gift:SetText(ns.Dates.IsoDay(row and row.gift or later(28)))
	for _, x in ipairs({ d.join, d.gift }) do x:SetEnabled(row == nil) end
	say(d.status, L[row and "SANTA_EDIT_HINT" or "SANTA_NEW_HINT"])
	d:Open()
	return d, today
end

function View:OpenNew() return open(self, nil) end

function View:OpenEdit()
	local row = S() and S():Event()
	if not (row and row.canEdit) then return nil end
	return open(self, row)
end

-- Writes what the window says. Returns the record, or false and why.
function View:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local spec = { title = d.titleBox:GetText(), note = d.note:GetText(), join = d.join:GetText(), gift = d.gift:GetText() }
	local rec, why
	local row = S():Event()
	if self.editing and row then rec, why = S():Edit(row.id, spec) else rec, why = S():NewEvent(spec) end
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self.error = nil
	self:Redraw()
	return rec
end

if ns.addon then
	ns.addon.SantaView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("SANTA_CHANGED", changed)
		ns.Bus:On("COMMUNITY_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.error, View.armed, View.preview = nil, nil, nil
			if View.dialog then View.dialog:Close() end
			changed()
		end)
	end
end
