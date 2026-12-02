-- QuestHolders: the panel at the right of the Quests page with who has a quest (M16.5; SPEC-20 §9; ui-style §9.6).
-- Lua 5.1. A click on a row of the page opens it, as the member card (UI/MemberCard.lua): beside the Accord window as a
-- window of its own; in the guild window's panel at the right of the table in a wide panel, over the table in a narrow
-- one, with a Back button there. One row per character that has the quest: name, level (in the colour of SPEC-20 §7 for
-- that character), class, online or offline and the zone if online, "Ready to turn in" or "Failed", the age of the data,
-- Whisper and Invite; at the bottom "Find a group for this quest".
--
-- Nothing is sent or posted by itself: the whisper box opens and an invitation goes out only on the player's click (the
-- game's own functions, through Compat), and "Find a group" only fills the form of the group finder.
--   Panel.Describe(row, ownLevel, at)   a plain function, tested offline:
--     { id, title, subtitle, token, canFind, rows = { { guid, name, classFile, className, level, levelToken, account,
--       online, status, ready, failed, part, age, prov, whisper, invite } } }
--   Panel:Show(row, frame), Panel:Hide(), Panel:Inset(), Panel:Place()   the hook of QuestsView:SetPanel
--   Panel:Close()          the close button: the row of the table is no longer chosen
--   Panel:Whisper(guid), Panel:Invite(guid), Panel:FindGroup()
local ADDON_NAME, ns = ...
ns = ns or {}
local Panel = {}
ns.QuestHolders, ns.modules = Panel, ns.modules or {}
ns.modules.QuestHolders = Panel

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, max, min = type, ipairs, math.max, math.min

Panel.INNER = 12           -- padding inside a character's row
Panel.LINE_GAP = 4
Panel.ROW_GAP = 8
Panel.BUTTON_WIDTH = 96
Panel.INVITE_WIDTH = 112      -- with its icon
Panel.FOOTER = 60          -- the room of "Find a group" at the bottom
Panel.WHEEL = 36
Panel.TICK = 30            -- the ages move on while the panel shows

Panel.row = nil            -- the quest row shown
Panel.status = nil         -- { text, token }: what the last click answered
Panel.combat = false

local function compat() return ns.Compat end
local function enabled() return ns.Features ~= nil and ns.Features.On("quests") end
local function escape(s) return ns.Contacts and ns.Contacts.Escape(s) or (tostring(s):gsub("|", "||")) end

local function inCombat() return Panel.combat or compat().InCombat() end

-- true when the character is in the player's party or raid (by GUID, or by name where the game hides the GUID).
function Panel.InGroup(guid, name)
	local T = ns.Transport
	local id = name and T and T.PeerId(name)
	for _, m in ipairs(compat().Group.Members()) do
		if m.guid == guid then return true end
		if id and m.name and T.PeerId(m.name) == id then return true end
	end
	return false
end

-- The spelling a whisper or an invitation takes (Transport.WhisperTarget, PR #209), else the roster's name.
function Panel.TargetName(name)
	local form = ns.Transport and ns.Transport.WhisperTarget(name)
	return form or name
end

-- "main" or "alt" for a character of an account with several characters (SPEC-05), else nil.
local function accountMark(guid)
	local g = ns.Accounts and ns.Accounts:GroupOf(guid)
	if not (g and #g.members > 1) then return nil end
	return L[g.main == guid and "CARD_MAIN" or "CARD_ALT"]
end

function Panel.Describe(row, ownLevel, at)
	if type(row) ~= "table" then return nil end
	at = at or compat().ServerTime()
	local Quests, P = ns.Quests, ns.Provenance
	local out = { id = row.id, title = escape(row.title), subtitle = ns.QuestsView.LevelText(row),
		token = ns.QuestsView.ColourToken(row), rows = {},
		canFind = ns.GroupsView ~= nil and ns.Groups ~= nil and ns.Groups.Enabled() }
	local fighting = inCombat()
	for _, h in ipairs(Quests.SortHolders(row.holders, ownLevel)) do
		local name = h.short or h.name
		local colour = Quests.Colour(h.level, h.questLevel)
		local status
		if not h.online then status = L["QUESTS_HOLDER_OFFLINE"]
		elseif h.zone and h.zone ~= "" then status = L["QUESTS_HOLDER_ONLINE_IN"]:format(escape(h.zone))
		else status = L["QUESTS_HOLDER_ONLINE"] end
		-- an online character's data is current: "now"; an offline one's is as old as its record
		local seen = h.online and at or h.time
		local reachable = not h.isSelf and h.name ~= nil
		out.rows[#out.rows + 1] = {
			guid = h.guid, name = name and escape(name) or "?", classFile = h.classFile,
			className = h.classFile and ns.Roster and ns.Roster.ClassName(h.classFile) or nil,
			level = h.level, levelToken = colour and ("quest-" .. colour) or "text-2",
			account = h.isSelf and L["QUESTS_HOLDER_YOU"] or accountMark(h.guid),
			online = h.online, status = status,
			ready = Quests.HasFlag(h.flags, ns.QuestLog.READY), failed = Quests.HasFlag(h.flags, ns.QuestLog.FAILED),
			part = h.part,
			age = h.online and L["AGO_NOW"] or P.AgeText(P.Age(h.time, at)),
			prov = { source = "shared", observedAt = seen, author = h.author or h.guid },
			whisper = reachable,
			invite = reachable and h.online and not fighting and not Panel.InGroup(h.guid, h.name),
		}
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The clicks
---------------------------------------------------------------------------------------------------------------------
local function answer(self, ok, text)
	self.status = text and { text = text, token = ok and "ok" or "err" } or nil
	self:Layout()
	return ok
end

-- The roster entry of another member: who it is and whether they are online, at the moment of the click.
local function member(guid)
	if not enabled() or guid == compat().Player.GUID() then return nil end
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if not e or e.notInGuild or not e.name then return nil end
	return e
end

-- Opens the chat box with a whisper typed in: the player writes it and sends it. Also for a character who is offline (the
-- game says so).
function Panel:Whisper(guid)
	local e = member(guid)
	if not e then return false end
	if compat().Chat.OpenWhisper(Panel.TargetName(e.name), "") then return answer(self, true) end
	return answer(self, false, L["QUESTS_WHISPER_FAILED"]:format(escape(e.short or e.name)))
end

function Panel:Invite(guid)
	local e = member(guid)
	if not e then return false end
	local who = escape(e.short or e.name)
	if not e.online then return answer(self, false, L["QUESTS_INVITE_OFFLINE"]:format(who)) end
	if inCombat() then return answer(self, false, L["QUESTS_INVITE_COMBAT"]) end
	if Panel.InGroup(guid, e.name) then return answer(self, false, L["QUESTS_INVITE_GROUPED"]:format(who)) end
	local Group = compat().Group
	if not Group.CanInvite() then return answer(self, false, L["GRP_ERR_LEADER"]) end
	if not Group.Invite(Panel.TargetName(e.name)) then return answer(self, false, L["NEW_INVITE_FAILED"]:format(who)) end
	return answer(self, true, L["NEW_INVITED"]:format(who))
end

-- The group finder's form with the kind "quest", the quest's name and its ideal levels (SPEC-20 §9.3, issue #383): only
-- Create is left to press. `row`: a quest row of the page (the detailed mode's own button), else the panel's.
function Panel:FindGroup(row)
	row = row or self.row
	if not (enabled() and row and ns.GroupsView) then return false end
	return ns.GroupsView:Compose("quest", row.title, { min = row.low, max = row.high })
end

---------------------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------------------
local function paintClass(fs, classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then Theme.ClassText(fs, c.r, c.g, c.b) else Theme.Text(fs, "text-1") end
end

local function stopTicker(f)
	if type(f.ticker) == "table" then f.ticker:Cancel() end
	f.ticker = nil
end

function Panel:Build(parent)
	local Card = ns.MemberCard
	local f = Widgets.SideSheet(parent, { width = Card.WIDTH, height = 200, onClose = function() Panel:Close() end,
		closeLabel = L["WINDOW_CLOSE"] })
	f:Hide()
	f:EnableMouse(true)
	f:EnableMouseWheel(true)
	-- on a narrow panel, the Back button takes the place of the close button
	f.back = Widgets.Button(f, { icon = ns.Assets.ActionIcon("CARD_BACK"), text = L["CARD_BACK"], style = "text", dense = true, onClick = function() Panel:Close() end })
	f.content = CreateFrame("Frame", nil, f)
	if f.content.SetClipsChildren then f.content:SetClipsChildren(true) end
	f.rows = {}
	f.find = Widgets.Button(f, { icon = ns.Assets.ActionIcon("QUESTS_FIND_GROUP"), text = L["QUESTS_FIND_GROUP"], style = "tonal", dense = true,
		onClick = function() Panel:FindGroup() end })
	f.message = Theme.NewText(f, "Small", "text-3")
	f.message:SetJustifyH("LEFT")
	f:SetScript("OnMouseWheel", function(_, delta) Panel:ScrollBy(-delta * Panel.WHEEL) end)
	f:SetScript("OnShow", function()
		stopTicker(f)
		f.ticker = compat().NewTicker(Panel.TICK, function() Panel:Refresh() end)
		Panel:Layout()
	end)
	f:SetScript("OnHide", function() stopTicker(f) end)
	self.frame = f
	return f
end

-- A character's row, pooled: a surface-2 card with its texts, the age at the right and its two buttons.
local function characterRow(f, i)
	local r = f.rows[i]
	if r then return r end
	r = Widgets.Card(f.content, { fill = "surface-2" })
	r:SetFrameLevel((f.content:GetFrameLevel() or 1) + 1)
	local function text(font, token, justify)
		local fs = Theme.NewText(r, font, token)
		fs:SetJustifyH(justify or "LEFT")
		return fs
	end
	r.name = text("BodyMedium", "text-1")
	r.level = text("Small", "text-2", "RIGHT")
	r.class = text("Small", "text-2")
	r.state = text("Small", "text-3")
	r.mark = text("Small", "ok")
	r.part = text("Small", "text-3")
	r.prov = Widgets.Provenance(r)
	r.invite = Widgets.Button(r, { text = L["NEW_INVITE"], style = "tonal", height = Widgets.HEIGHT.small,
		width = Panel.INVITE_WIDTH, icon = "person_check", onClick = function() Panel:Invite(r.guid) end })
	r.whisper = Widgets.Button(r, { icon = ns.Assets.ActionIcon("NEW_WHISPER"), text = L["NEW_WHISPER"], style = "text", height = Widgets.HEIGHT.small,
		width = Panel.BUTTON_WIDTH, onClick = function() Panel:Whisper(r.guid) end })
	f.rows[i] = r
	return r
end

-- Fills a row with `d` at the width `width`; returns its height.
local function drawRow(r, d, width)
	local pad = Panel.INNER
	local text = width - 2 * pad
	r.guid = d.guid
	local y = pad
	local function line(fs, value, w, token)
		fs:ClearAllPoints()
		if not value then
			fs:SetText("")
			fs:Hide()
			return
		end
		fs:SetPoint("TOPLEFT", r, "TOPLEFT", pad, -y)
		fs:SetWidth(w or text)
		fs:SetText(value)
		if token then Theme.Text(fs, token) end
		fs:Show()
		y = y + max(14, fs:GetStringHeight() or 14) + Panel.LINE_GAP
	end
	r.level:ClearAllPoints()
	r.level:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, -y)
	r.level:SetText(d.level and Theme.WithCue(d.levelToken, L["CARD_LEVEL"]:format(d.level)) or "")
	Theme.Text(r.level, d.levelToken)
	line(r.name, d.name, max(60, text - (r.level:GetStringWidth() or 0) - 8))
	paintClass(r.name, d.classFile)
	local who = d.className
	if d.account then who = who and (who .. " · " .. d.account) or d.account end
	r.prov:SetSource(d.prov)
	r.prov:ClearAllPoints()
	r.prov:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, -y)
	line(r.class, who or " ", max(60, text - (r.prov:GetWidth() or 0) - 8))
	line(r.state, d.status, nil, d.online and "ok" or "text-3")
	local mark = d.failed and L["QUESTS_HOLDER_FAILED"] or (d.ready and L["QUESTS_HOLDER_READY"]) or nil
	line(r.mark, mark, nil, d.failed and "err" or "ok")
	line(r.part, d.part and L["QUESTS_HOLDER_PART"] or nil)
	r.invite:SetShown(d.invite == true)
	r.whisper:SetShown(d.whisper == true)
	r.invite:ClearAllPoints()
	r.invite:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, -y)
	r.whisper:ClearAllPoints()
	if d.invite then r.whisper:SetPoint("RIGHT", r.invite, "LEFT", -8, 0)
	else r.whisper:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, -y) end
	if d.whisper then y = y + Widgets.HEIGHT.small + Panel.LINE_GAP end
	local h = y + pad - Panel.LINE_GAP
	r:SetSize(width, h)
	r:Show()
	return h
end

function Panel:Layout()
	local f, d = self.frame, self.description
	if not (f and d and f:IsShown()) then return end
	local Card = ns.MemberCard
	local width = f:GetWidth() or 0
	if width < 100 then width = Card.WIDTH end
	local pad = self.detached and Card.PAD or Card.DENSE_PAD
	if f.pad ~= pad then f:SetPad(pad) end
	f.title:SetText(d.title)
	f:SetTitleEnd(self.narrow and (pad + (f.back:GetWidth() or 64)) or (pad + 32))
	f.subtitle:SetText(d.subtitle)
	Theme.Text(f.subtitle, d.token)
	f.back:ClearAllPoints()
	f.back:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(pad - 8), -(f.header - 36) / 2)
	f.back:SetShown(self.narrow == true)
	f.close:SetShown(self.narrow ~= true)
	local footer = 12
	f.find:SetShown(d.canFind)
	if d.canFind then
		f.find:ClearAllPoints()
		f.find:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", pad, 12)
		f.find:SetWidth(width - 2 * pad)
		footer = Panel.FOOTER
	end
	local status = self.status
	f.message:SetText(status and status.text or "")
	if status then
		Theme.Text(f.message, status.token)
		f.message:ClearAllPoints()
		f.message:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", pad, footer)
		f.message:SetWidth(width - 2 * pad)
		footer = footer + max(14, f.message:GetStringHeight() or 14) + 8
	end
	f.content:ClearAllPoints()
	f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -f.header)
	f.content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, footer)
	local y = 0
	for i, data in ipairs(d.rows) do
		local r = characterRow(f, i)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f.content, "TOPLEFT", pad, -(y - (self.scroll or 0)))
		y = y + drawRow(r, data, width - 2 * pad) + Panel.ROW_GAP
	end
	for i = #d.rows + 1, #f.rows do f.rows[i]:Hide() end
	self.contentHeight = y
	-- a list that got shorter must not stay scrolled past its end
	local limit = self:MaxScroll()
	if (self.scroll or 0) > limit then
		self.scroll = limit
		self:Layout()
	end
end

function Panel:MaxScroll()
	local f = self.frame
	local view = f and f.content and f.content:GetHeight() or 0
	if not view or view <= 0 or not self.contentHeight then return 0 end
	return max(0, self.contentHeight - view)
end

function Panel:ScrollBy(delta)
	local target = max(0, min((self.scroll or 0) + delta, self:MaxScroll()))
	if target == (self.scroll or 0) then return false end
	self.scroll = target
	self:Layout()
	return true
end

-- Beside the Accord window; in the guild window's panel under the chips, at the right of the table or, narrow, over it.
function Panel:Place()
	local f, view = self.frame, ns.QuestsView.frame
	if not (f and view) then return end
	local Card = ns.MemberCard
	local win = Card.DetachedHost()
	self.detached = win ~= nil
	f:ClearAllPoints()
	if win then
		self.narrow = false
		Card.PlaceDetached(f, win)
		return
	end
	local width = view:GetWidth() or 0
	self.narrow = width > 0 and width < Card.WIDE
	if self.narrow then
		f:SetPoint("TOPLEFT", view.chips, "BOTTOMLEFT", 0, -ns.QuestsView.GAP)
		f:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
	else
		f:SetPoint("TOPRIGHT", view.chips, "BOTTOMRIGHT", 0, -ns.QuestsView.GAP)
		f:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
		f:SetWidth(Card.WIDTH)
	end
	f:SetFrameLevel((view:GetFrameLevel() or 1) + 20)
end

-- The room the table leaves at its right.
function Panel:Inset()
	local f = self.frame
	if f and f:IsShown() and not self.narrow and not self.detached then return ns.MemberCard.WIDTH + 8 end
	return 0
end

function Panel:Show(row, view)
	if not (row and view) then return false end
	if not self.frame then self:Build(view) end
	if not self.row or self.row.id ~= row.id then self.scroll, self.status = 0, nil end
	self.row = row
	self.description = Panel.Describe(row, ns.Quests:PlayerLevel())
	self:Place()
	self.frame:Show()
	self:Layout()
	return true
end

function Panel:Hide()
	self.row, self.description, self.status = nil, nil, nil
	if self.frame then self.frame:Hide() end
end

function Panel:IsShown() return self.frame ~= nil and self.frame:IsShown() end

function Panel:Close()
	local V = ns.QuestsView
	if V.selected then V:Choose(V.selected) else self:Hide() end
end

-- The same quest described again: the ages, the group, combat.
function Panel:Refresh()
	if not (self.row and self:IsShown() and self.frame:IsVisible()) then return end
	self.description = Panel.Describe(self.row, ns.Quests:PlayerLevel())
	self:Layout()
end

if ns.QuestsView then ns.QuestsView:SetPanel(Panel) end
-- beside the Accord window, it takes the side with room again when the window moved (UI/MemberCard.lua PlaceDetached)
if ns.Window and ns.Window.WhenMoved then
	ns.Window.WhenMoved(function()
		if Panel.detached and Panel:IsShown() then Panel:Place() Panel:Layout() end
	end)
end

if ns.addon then
	ns.addon.QuestHolders = Panel
	LibStub("AceEvent-3.0"):Embed(Panel)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not enabled() then return end
			Panel:RegisterEvent("GROUP_ROSTER_UPDATE", function() Panel:Refresh() end)
			-- the lockdown starts after PLAYER_REGEN_DISABLED, so the event itself says it
			Panel:RegisterEvent("PLAYER_REGEN_DISABLED", function()
				Panel.combat = true
				Panel:Refresh()
			end)
			Panel:RegisterEvent("PLAYER_REGEN_ENABLED", function()
				Panel.combat = false
				Panel:Refresh()
			end)
		end)
	end
end
