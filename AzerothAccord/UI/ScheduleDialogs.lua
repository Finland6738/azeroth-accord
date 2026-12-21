-- ScheduleDialogs: the two questions of the page Schedule (M32.5; SPEC-30 §3.3, §8; EVT-19, EVT-52). Lua 5.1. Only while the switch `schedule` is on.
--
--   Ask      one question before something that cannot be taken back (cancel an event with its reason, delete one, drop what was written): a title,
--            a text, optionally a field, a button to confirm and a button to keep. Esc keeps; Enter in the field confirms.
--   Ranks    who may make official events besides the officers, and from which rank a member may make a run (EVT-52, Q297): rank by rank, kept with its
--            name, so that a rank that was renamed stops counting until it is chosen again. Like the dialog "Who writes" of the handbook.
-- Nothing is written before the button of the dialog is pressed.
--   D:Ask{ title, text, confirm, keep, field = { label, max } | nil, onConfirm(text) -> nil | a text to show }    D:Confirm(), D:Dismiss()
--   D:Ranks()     D:ToggleRank(index), D:SetFrom(index | nil), D:SaveRanks()
local ADDON_NAME, ns = ...
ns = ns or {}
local D = {}
ns.ScheduleDialogs, ns.modules = D, ns.modules or {}
ns.modules.ScheduleDialogs = D

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, max = ipairs, math.max
local FM = ns.ScheduleFormModel

D.NAME_ASK, D.NAME_RANKS = "AzerothAccordScheduleAsk", "AzerothAccordScheduleRanks"
D.WIDTH, D.PAD = 440, 24
D.ask = nil       -- the question that is open: the spec and the text of its field
D.ranks = nil     -- the dialog of the ranks that is open: { official = set, from = index | nil, said }

---------------------------------------------------------------------------------------------------------------------
-- A question
---------------------------------------------------------------------------------------------------------------------
local function buildAsk()
	local d = Widgets.Dialog(UIParent, D.NAME_ASK, { width = D.WIDTH, height = 240 })
	local card = d.card
	d:SetTitle("")
	d.text = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.text:SetWordWrap(true)
	d.label = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.field = Widgets.EditBox(card, { width = D.WIDTH - 2 * D.PAD, height = 32, onChange = function(value, user)
		if user and D.ask then D.ask.value, D.ask.error = value, nil D:DrawAsk() end
	end })
	d.say = Widgets.Text(card, "Small", "warn", "LEFT")
	d.say:SetWordWrap(true)
	d.keep = Widgets.Button(card, { text = "", style = "text", dense = true, onClick = function() D:Dismiss() end })
	d.confirm = Widgets.Button(card, { text = "", style = "filled", dense = true, confirm = true, onClick = function() D:Confirm() end })
	d:SetActions({ d.keep, d.confirm })
	Widgets.FormKeys({ d.field }, d.confirm)
	d:HookScript("OnHide", function() D.ask = nil end)
	return d
end

function D:DrawAsk()
	local a, d = self.ask, self.askDialog
	if not (a and d) then return end
	local W = D.WIDTH - 2 * D.PAD
	d.title:SetText(a.spec.title)
	d.text:SetText(a.spec.text or "")
	d.text:ClearAllPoints()
	d.text:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -62)
	d.text:SetWidth(W)
	local y = 62 + max(16, d.text:GetStringHeight() or 0) + 12
	local field = a.spec.field
	d.label:SetShown(field ~= nil)
	d.field:SetShown(field ~= nil)
	if field then
		d.label:SetText(field.label or "")
		d.label:ClearAllPoints()
		d.label:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -y)
		d.field:ClearAllPoints()
		d.field:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -(y + 16))
		d.field.edit:SetMaxLetters(field.max or 0)
		if d.field:GetText() ~= (a.value or "") then d.field:SetText(a.value or "") end
		y = y + 16 + 32 + 8
	end
	Widgets.Say(d.say, a.error or "", "warn")
	d.say:ClearAllPoints()
	d.say:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -y)
	d.say:SetWidth(W)
	if a.error then y = y + max(14, d.say:GetStringHeight() or 0) + 8 end
	d.keep:SetLabel(a.spec.keep or L["EVTF_KEEP"])
	d.confirm:SetLabel(a.spec.confirm)
	d.card:SetHeight(y + 24 + 40 + 8)
end

function D:Ask(spec)
	if not (spec and CreateFrame and UIParent and Widgets.Dialog) then return false end
	self.ask = { spec = spec, value = "" }
	self.askDialog = self.askDialog or buildAsk()
	self.askDialog.field:SetText("")
	self:DrawAsk()
	self.askDialog:Open()
	return true
end

function D:Dismiss()
	self.ask = nil
	if self.askDialog then self.askDialog:Close() end
end

-- The button: what is asked is done, and a refusal says why in the dialog and keeps it.
function D:Confirm()
	local a = self.ask
	if not a then return false end
	local why = a.spec.onConfirm and a.spec.onConfirm(a.value or "")
	if why then
		a.error = why
		self:DrawAsk()
		return false
	end
	self:Dismiss()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The ranks
---------------------------------------------------------------------------------------------------------------------
local function buildRanks()
	local d = Widgets.Dialog(UIParent, D.NAME_RANKS, { width = D.WIDTH, height = 380 })
	d:SetTitle(L["EVTF_RANKS_TITLE"])
	local card = d.card
	d.headO = Widgets.Text(card, "BodyMedium", "text-1", "LEFT")
	d.headO:SetText(L["EVTF_RANKS_O"])
	d.chips = {}
	d.officers = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.officers:SetWordWrap(true)
	d.headM = Widgets.Text(card, "BodyMedium", "text-1", "LEFT")
	d.headM:SetText(L["EVTF_RANKS_M"])
	d.from = Widgets.Select(card, { width = 220, onSelect = function(id) D:SetFrom(id >= 0 and id or nil) end })
	d.say = Widgets.Text(card, "Small", "warn", "LEFT")
	d.say:SetWordWrap(true)
	d.close = Widgets.Button(card, { text = L["EVTF_CLOSE_DIALOG"], style = "text", dense = true, onClick = function() D:CloseRanks() end })
	d.save = Widgets.Button(card, { icon = ns.Assets.ActionIcon("EVT_SAVE"), text = L["EVT_SAVE"], style = "filled", dense = true, onClick = function() D:SaveRanks() end })
	d:SetActions({ d.close, d.save })
	d:HookScript("OnHide", function() D.ranks = nil end)
	return d
end

function D:DrawRanks()
	local r, d = self.ranks, self.ranksDialog
	if not (r and d) then return end
	local W = D.WIDTH - 2 * D.PAD
	d.headO:ClearAllPoints()
	d.headO:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -62)
	local shown, officers = {}, {}
	for _, rank in ipairs(ns.Compat.Guild.Ranks()) do
		local i = rank.index
		if i >= 1 and i <= 9 then
			if ns.Compat.Guild.RankIsOfficer(i) then officers[#officers + 1] = rank.name
			else
				local chip = d.chips[i]
				if not chip then
					chip = Widgets.Chip(d.card, { text = rank.name, onClick = function(c) D:ToggleRank(c.rank) end })
					d.chips[i] = chip
				end
				chip.rank = i
				chip:SetLabel(rank.name)
				chip:SetSelected(r.official[i] == true)
				chip:Show()
				shown[#shown + 1] = chip
			end
		end
	end
	for i, chip in pairs(d.chips) do
		local live = false
		for _, c in ipairs(shown) do if c == chip then live = true end end
		if not live then chip:Hide() end
	end
	local y = 62 + 24
	y = y + Widgets.Flow(d.card, shown, W, 32, 8, D.PAD, y) + 8
	d.officers:SetText(#officers > 0 and L["EVTF_RANKS_OFFICERS"]:format(table.concat(officers, ", ")) or "")
	d.officers:ClearAllPoints()
	d.officers:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -y)
	d.officers:SetWidth(W)
	y = y + (#officers > 0 and max(14, d.officers:GetStringHeight() or 0) + 12 or 4)
	d.headM:ClearAllPoints()
	d.headM:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -y)
	d.from:ClearAllPoints()
	d.from:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -(y + 24))
	local choices = { { id = -1, text = L["EVTF_EVERYBODY"] } }
	for _, c in ipairs(FM.RankChoices(1)) do choices[#choices + 1] = { id = c.id, text = L["EVT_FROM_RANK"]:format(c.text) } end
	d.from:SetChoices(choices)
	d.from:Select(r.from or -1, true)
	y = y + 24 + 32 + 12
	local said = r.said or (#r.stale > 0 and { text = L["EVTF_RANKS_STALE"]:format(table.concat(r.stale, ", ")), token = "warn" })
	Widgets.Say(d.say, said and said.text or "", said and said.token or "text-3")
	d.say:ClearAllPoints()
	d.say:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.PAD, -y)
	d.say:SetWidth(W)
	if said then y = y + max(14, d.say:GetStringHeight() or 0) + 8 end
	d.card:SetHeight(y + 24 + 40 + 8)
end

function D:Ranks()
	if not (FM.CanChooseRanks() and CreateFrame and UIParent and Widgets.Dialog) then return false end
	local own = FM.Ranks()
	self.ranks = { official = own.official, from = own.from, stale = own.stale }
	self.ranksDialog = self.ranksDialog or buildRanks()
	self:DrawRanks()
	self.ranksDialog:Open()
	return true
end

function D:ToggleRank(index)
	local r = self.ranks
	if not r then return end
	r.official[index], r.said = not r.official[index] or nil, nil
	self:DrawRanks()
end

function D:SetFrom(index)
	local r = self.ranks
	if not r then return end
	r.from, r.said = index, nil
	self:DrawRanks()
end

function D:CloseRanks()
	self.ranks = nil
	if self.ranksDialog then self.ranksDialog:Close() end
end

-- Writes the choice: one record of `guildcfg`. A refusal says why and keeps the dialog.
function D:SaveRanks()
	local r = self.ranks
	if not r then return false end
	local ok, why = FM.SaveRanks(r.official, r.from)
	if not ok then
		r.said = { text = why, token = "warn" }
		self:DrawRanks()
		return false
	end
	self:CloseRanks()
	ns.ScheduleView.message = { text = L["EVTF_RANKS_SAVED"], token = "ok" }
	ns.ScheduleView:Draw()
	return true
end

if ns.addon then ns.addon.ScheduleDialogs = D end
