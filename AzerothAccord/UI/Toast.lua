-- Toast: the on-screen box of a notice (SPEC-13 §3.4, M9.3). Lua 5.1.
-- A frame of the addon at the top centre, under the zone where the game writes its errors, in the theme of the addon: one
-- notice at a time for SECONDS, a click opens its view (and marks it read), a right click closes it. At most QUEUE wait;
-- the ones beyond are summed up in one "N more notices" box, which opens the Notices page. The game's own alert frames
-- and warning systems are never used (no taint). The frame is unprotected and is made when the first notice comes out.
--   Toast:Push(entry)   shows an entry of Data/Notify.lua, or queues it
--   Toast:Act()         runs the button of the box on screen (a kind with an action) and closes it
--   Toast:Close()       closes the box on screen and shows the next one; while notices are held (SPEC-13 §4) the
--                       ones waiting stay until Toast:Resume()
--   Toast:Resume()      shows the next waiting one when nothing is on screen
--   Toast:Reset()       drops everything
local ADDON_NAME, ns = ...
ns = ns or {}
local Toast = {}
ns.Toast, ns.modules = Toast, ns.modules or {}
ns.modules.Toast = Toast

local type, remove, max = type, table.remove, math.max

Toast.SECONDS = 6
Toast.QUEUE = 3
Toast.WIDTH = 360
Toast.PAD = 12
Toast.TOP = -180          -- under UIErrorsFrame

Toast.queue = {}
Toast.over = 0
Toast.current = nil       -- the entry on screen, or { more = n } for the summary
local serial = 0

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme

local function build()
	local f = CreateFrame("Button", "AzerothAccordToast", UIParent)
	f:SetFrameStrata("DIALOG")
	f:SetSize(Toast.WIDTH, 60)
	f:SetPoint("TOP", UIParent, "TOP", 0, Toast.TOP)
	-- the look of a snackbar (docs/specs/ui-style.md §9.6): inverse colours, radius 4, no ring
	f.parts = Theme.Panel(f, { radius = "extra-small", fill = "inverse-surface", border = false, shadow = true })
	f.title = Widgets.Text(f, "Eyebrow", "inverse-on-surface", "LEFT")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", Toast.PAD, -Toast.PAD)
	f.text = Widgets.Text(f, "Body", "inverse-on-surface", "LEFT")
	f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
	f.text:SetWidth(Toast.WIDTH - 2 * Toast.PAD)
	f.text:SetWordWrap(true)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:SetScript("OnClick", function(_, button)
		if button ~= "RightButton" then Toast:Open() end
		Toast:Close()
	end)
	-- the button of a notice that has an action (the rare sightings' Share)
	f.action = Widgets.Button(f, { text = "", style = "tonal", dense = true, onClick = function() Toast:Act() end })
	f.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Toast.PAD, Toast.PAD)
	f.action:Hide()
	f:Hide()
	Toast.frame = f
	return f
end

local function show(item)
	local f = Toast.frame or build()
	Toast.current = item
	serial = serial + 1
	local mine = serial
	if item.more then
		f.title:SetText(L["ADDON_TITLE"])
		f.text:SetText(L["NOTICE_TOAST_MORE"]:format(item.more))
	else
		local def = ns.Notify:Module(item.module)
		f.title:SetText(def and L[def.label] or L["ADDON_TITLE"])
		f.text:SetText((ns.Notify.Text(item):gsub("[\r\n]+", " ")))
	end
	local action = not item.more and ns.Notify:Action(item) or nil
	f.action:SetShown(action ~= nil)
	local extra = 0
	if action then
		f.action:SetLabel(L[action.label])
		extra = f.action:GetHeight() + 6
	end
	f:SetHeight(max(48, 2 * Toast.PAD + (f.title:GetStringHeight() or 0) + 6 + (f.text:GetStringHeight() or 0) + extra))
	f:Show()
	ns.Compat.After(action and action.seconds or Toast.SECONDS, function() if mine == serial then Toast:Close() end end)
end

function Toast:Push(entry)
	if type(entry) ~= "table" then return false end
	if not self.current and #self.queue == 0 then
		show(entry)
	elseif #self.queue < Toast.QUEUE then
		self.queue[#self.queue + 1] = entry
	else
		self.over = self.over + 1
	end
	return true
end

-- What a click on the box on screen opens.
function Toast:Open()
	local item = self.current
	if not item then return false end
	if not item.more then return ns.Notify:Open(item) end
	if ns.ActionsView and ns.Shell and ns.Shell:OpenView("actions") then return ns.ActionsView:ShowPage("notices") end
	return false
end

-- The button of the box on screen.
function Toast:Act()
	local item = self.current
	if not item or item.more then return false end
	local ok = ns.Notify:RunAction(item)
	self:Close()
	return ok
end

function Toast:Resume()
	if not self.current and (#self.queue > 0 or self.over > 0) then self:Close() end
end

function Toast:Close()
	self.current = nil
	serial = serial + 1
	if ns.Notify:Holding() then   -- nothing pops up now
		if self.frame then self.frame:Hide() end
		return
	end
	local nextOne = remove(self.queue, 1)
	if not nextOne and self.over > 0 then
		nextOne, self.over = { more = self.over }, 0
	end
	if nextOne then
		show(nextOne)
	elseif self.frame then
		self.frame:Hide()
	end
end

function Toast:Reset()
	self.queue, self.over, self.current = {}, 0, nil
	serial = serial + 1
	if self.frame then self.frame:Hide() end
end

if ns.addon then ns.addon.Toast = Toast end
