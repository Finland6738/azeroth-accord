-- CopyWindow: the only window of a copied file (owner, 2026-12-16; Data/OwnKey.lua, SPEC-29 §10.3). Lua 5.1. It is there only while the
-- new sync engine runs, which no published version does, and only after the check at login said that the saved data of Accord on this
-- computer belong to another player: another BattleTag, on a character that the file does not know.
--
-- No tabs: Shell:Attach opens this window in place of the guild window's panel and the standalone one. It says what happened in plain
-- words and offers one way out, "Start again", which asks for a confirmation and then empties the tables listed in OwnKey.WIPE. It never
-- tells the player to delete the addon: the saved data are in the WTF folder and would stay.
local ADDON_NAME, ns = ...
ns = ns or {}
local Win = {}
ns.CopyWindow, ns.modules = Win, ns.modules or {}
ns.modules.CopyWindow = Win

local L, Widgets = ns.L, ns.Widgets

Win.WIDTH, Win.HEIGHT = 520, 460

-- true while Accord shows nothing but this window.
function Win:Holds() return ns.OwnKey ~= nil and ns.OwnKey.Foreign() end

local function build()
	local d = Widgets.Dialog(UIParent, "AzerothAccordCopyWindow", { width = Win.WIDTH, height = Win.HEIGHT })
	local card, pad = d.card, Widgets.DIALOG.pad
	d:SetTitle(L["FOREIGN_TITLE"])
	d.text = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.text:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -10)
	d.text:SetWidth(Win.WIDTH - 2 * pad)
	d.text:SetWordWrap(true)
	d.text:SetText(L["FOREIGN_TEXT"])
	d.status = Widgets.Text(card, "Small", "warn", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, 76)
	d.status:SetWidth(Win.WIDTH - 2 * pad)
	d.status:SetWordWrap(true)
	d.again = Widgets.Button(card, { icon = ns.Assets.ActionIcon("FOREIGN_AGAIN"), text = L["FOREIGN_AGAIN"], style = "filled", onClick = function() Win:StartAgain() end })
	d.close = Widgets.Button(card, { text = L["COPY_CLOSE"], style = "text", onClick = function() d:Close() end })
	d:SetActions({ d.close, d.again })
	return d
end

local function paint(d)
	local armed = Widgets.IsArmed(d, "again")
	d.again:SetLabel(L[armed and "CONFIRM_BUTTON" or "FOREIGN_AGAIN"])
	Widgets.Say(d.status, armed and L["FOREIGN_SURE"] or "", "warn")
end

function Win:Open()
	if not self:Holds() then return nil end
	local S = ns.Shell
	if S and S.host and S.host.onLeave then S.host.onLeave() end   -- the tabs that were open close
	if not self.dialog then self.dialog = build() end
	local d = self.dialog
	d.confirmArm = nil
	paint(d)
	d:Open()
	return d
end

-- The first click arms, the second one (Widgets.CONFIRM_GUARD later) deletes and loads the interface again.
function Win:StartAgain()
	local d = self.dialog
	if not (d and self:Holds()) then return false end
	if not Widgets.Confirmed(d, "again") then paint(d) return false, "armed" end
	return ns.OwnKey.StartAgain()
end

if ns.addon then ns.addon.CopyWindow = Win end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("copywindow", function() if ns.CopyWindow then ns.CopyWindow:Open() end end)
