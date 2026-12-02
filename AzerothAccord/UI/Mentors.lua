-- MentorsView: the "Mentors" page of the Guild destination (a mode of the Reputation view until M13.7), the dialog of the own offer, and, for the officers, the mentors
-- suggested to the new members: the third tab of the Trials page and a section of the member card (M12.5; SPEC-16 §6).
-- Lua 5.1.
-- The list is a table (ui-style §9.9); the suggestions, grouped by new member, have a "Sort by" menu.
-- The list is for every member; the pairs only for who may see them (Mentors.CanSeePairs). Only with the switch "recruit".
-- Whisper opens the chat box with "/w Name": the player writes and sends, the addon sends nothing (RC-01, SOC-20).
--   View.ListRows(opts)          the offers the mode shows: opts = { topic, search }
--   View.PairLines(data, search, order, desc)   the lines of the suggestions: { { text, heading, muted, guid (Whisper) } },
--                                the new members in the suggested order, by name or by the day they joined
--   View.Reasons(candidate)      why a mentor is suggested
--   View:Offer() / View:Leave()  one click each
--   View:OpenDialog()            the own offer: View:Toggle(topic), View:Save(note)
--   View:Whisper(guid)
--   View.CardSection(entry)      "Suggested mentors" on the card of a new member
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.MentorsView, ns.modules = View, ns.modules or {}
ns.modules.MentorsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min

View.ROW_HEIGHT = 44
View.LINE_HEIGHT = 36
View.TOP = 84                  -- the own offer and the topic filter
View.MARK = 16                 -- the room of the class mark before a name
View.WIDTH, View.HEIGHT = 460, 330
View.topic = nil               -- the topic filter (nil: all)
View.search = ""             -- the panel's search on this page

local function M() return ns.Mentors end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.TopicText(id) return L["MEN_TOPIC_" .. tostring(id):upper()] end

function View.TopicsText(topics)
	local out = {}
	for i, id in ipairs(topics or {}) do out[i] = View.TopicText(id) end
	if #out == 0 then return L["MEN_NO_TOPICS"] end
	return table.concat(out, ", ")
end

local ERRORS = { account = "MEN_ERR_ACCOUNT", note = "MEN_ERR_NOTE", rate = "MEN_ERR_RATE", guild = "NOT_IN_GUILD",
	notopic = "MEN_ERR_NOTOPIC", reason = "MEN_ERR_REASON" }

function View.ErrorText(why)
	if why == "note" then return L["MEN_ERR_NOTE"]:format(M().NOTE_MAX) end
	return L[ERRORS[why] or "MEN_ERR_OTHER"]
end

function View.Reasons(c)
	local out = {}
	if (c.together or 0) > 0 then
		out[#out + 1] = L["MEN_WHY_TOGETHER"]:format(L["SOC_HOURS"]:format(floor(c.together / 6 + 0.5) / 10))
	end
	if (c.shared or 0) > 0 then out[#out + 1] = L["MEN_WHY_SHARED"] end
	if c.sameGroup then out[#out + 1] = L["MEN_WHY_GROUP"] end
	if #out == 0 then out[1] = L["MEN_WHY_NONE"] end
	if (c.hours or 0) > 0 then out[#out + 1] = L["MEN_WHY_HOURS"] end
	return table.concat(out, " · ")
end

local function newcomerText(row)
	local parts = {}
	if row.trial then parts[#parts + 1] = L["MEN_NEW_TRIAL"] end
	if row.joined then parts[#parts + 1] = L["MEN_NEW_JOINED"]:format(date("!%Y-%m-%d", row.joined)) end
	return L["MEN_NEW_LINE"]:format(escape(row.name), table.concat(parts, " · "))
end

local function mentorText(c)
	return L[c.first and "MEN_FIRST" or "MEN_ALSO"]:format(escape(c.name), View.Reasons(c))
end

-- The new members of the suggestions in the chosen order ("suggested": the data's own).
local function ordered(rows, order, desc)
	if order == "name" then return Widgets.Sorted(rows, function(r) return tostring(r.name) end, desc) end
	if order == "joined" then return Widgets.Sorted(rows, function(r) return r.joined end, desc) end
	if not desc then return rows end
	local out = {}
	for i = #rows, 1, -1 do out[#out + 1] = rows[i] end
	return out
end

-- The lines of the suggestions; `search` filters by the name of the new member or of a mentor.
function View.PairLines(data, search, order, desc)
	local out = {}
	local needle = search and search ~= "" and Fold(search) or nil
	local function matches(row)
		if not needle or Fold(tostring(row.name)):find(needle, 1, true) then return true end
		for _, c in ipairs(row.mentors) do
			if Fold(tostring(c.name)):find(needle, 1, true) then return true end
		end
		return false
	end
	if #data.rows == 0 then
		out[1] = { text = L["MEN_PAIRS_EMPTY"]:format(M().NEW_DAYS), muted = true }
		return out
	end
	if data.computing then out[#out + 1] = { text = L["MEN_PAIRS_COMPUTING"], muted = true } end
	if data.mentors == 0 then out[#out + 1] = { text = L["MEN_PAIRS_NO_MENTOR"], muted = true } end
	for _, row in ipairs(ordered(data.rows, order, desc)) do
		if matches(row) then
			out[#out + 1] = { text = newcomerText(row), heading = true, guid = row.guid }
			local first = false
			for _, c in ipairs(row.mentors) do
				first = first or c.first
				out[#out + 1] = { text = mentorText(c), guid = c.guid }
			end
			if #row.mentors > 0 and not first then
				out[#out + 1] = { text = L["MEN_FULL"]:format(M().MAX_PER_MENTOR), muted = true }
			end
		end
	end
	return out
end

function View:Whisper(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	local name = e and (e.name or e.short)
	return name ~= nil and ns.Compat.Chat.OpenWhisper(name, "") or false
end

---------------------------------------------------------------------------------------------------------------------
-- The own offer
---------------------------------------------------------------------------------------------------------------------
local function result(ok, why)
	View.error = not ok and View.ErrorText(why) or nil
	View:Redraw()
	if ok then return true end
	return false, why
end

-- Opens the dialog to join: at least one topic must be chosen before Save lists this character (owner, 2026-12-01).
function View:Offer()
	if M():Own() then return self:OpenDialog() end
	return self:OpenDialog(true)
end

function View:Leave()
	local ok, why = M():Leave()
	if self.dialog then self.dialog:Close() end
	return result(ok == true, why)
end

local function byteCount(d)
	local n = #M().CleanNote(d.note:GetText())
	say(d.count, L["MEN_NOTE_COUNT"]:format(n, M().NOTE_MAX), n > M().NOTE_MAX and "err" or "text-3")
end

local function buildDialog()
	local w = View.WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordMentorDialog", { width = w, height = View.HEIGHT })
	local card = d.card
	d:SetTitle("")
	d.title:SetText(L["MEN_DIALOG_TITLE"])
	d.topicsLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.topicsLabel:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -58)
	d.topicsLabel:SetText(L["MEN_TOPICS"])
	d.chips = {}
	local order = {}
	-- the chips flow in the width of the dialog (a chosen one grows by its check) and what follows moves under them
	local function placeChips()
		local h = Widgets.Flow(card, order, w - 48, Widgets.HEIGHT.small, 8, 24, 80)
		local y = 80 + h + 12
		d.noteLabel:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		d.note:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -(y + 20))
		d.count:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -(y + 64))
		d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -(y + 84))
		card:SetHeight(math.max(View.HEIGHT, y + 84 + 32 + 64))
	end
	for i, id in ipairs(M().TOPICS) do
		local chip = Widgets.Chip(card, { text = View.TopicText(id), onClick = function() View:Toggle(id) end })
		d.chips[id], order[i] = chip, chip
	end
	d.noteLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.noteLabel:SetText(L["MEN_NOTE"])
	d.note = Widgets.EditBox(card, { width = w - 48, dense = true, maxLetters = 80,
		onChange = function() if View.dialog then byteCount(View.dialog) end end,
		onEnter = function() View:Save() end })
	d.count = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("MEN_SAVE"), text = L["MEN_SAVE"], style = "filled", onClick = function() View:Save() end })
	d.close = Widgets.Button(card, { text = L["COPY_CLOSE"], style = "text", onClick = function() d:Close() end })
	d:SetActions({ d.close, d.ok })
	placeChips()
	for _, chip in ipairs(order) do chip.onResize = placeChips end
	return d
end

-- The dialog of the account's offer: to change it while it is on the list, or, `joining`, to offer this character.
-- Returns it, or nil.
function View:OpenDialog(joining)
	local rec = M() and M():Own()
	if not (rec or joining) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	d.joining = rec == nil
	d.topics = {}
	for _, id in ipairs(rec and rec.topics or {}) do d.topics[id] = true end
	for id, chip in pairs(d.chips) do chip:SetSelected(d.topics[id] == true) end
	d.note:SetText(rec and rec.note or "")
	byteCount(d)
	say(d.status, L["MEN_TOPICS_NEEDED"] .. " " .. L["MEN_PAIRS_NOTE"])
	d:Open()
	return d
end

function View:Toggle(id)
	local d = self.dialog
	if not (d and d.chips[id]) then return false end
	d.topics[id] = not d.topics[id] or nil
	d.chips[id]:SetSelected(d.topics[id] == true)
	return d.topics[id] == true
end

function View:Save(note)
	local d = self.dialog
	if not d then return false, "none" end
	local topics = {}
	for _, id in ipairs(M().TOPICS) do if d.topics[id] then topics[#topics + 1] = id end end
	local text = note or d.note:GetText()
	local rec, why
	if d.joining then rec, why = M():Join(topics, text) else rec, why = M():Edit(topics, text) end
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	return result(true)
end

---------------------------------------------------------------------------------------------------------------------
-- Officers: take an offer off the list, with a message to the player
---------------------------------------------------------------------------------------------------------------------
local function buildRemove()
	local D = Widgets.DIALOG
	local w = 420
	local d = Widgets.Dialog(UIParent, "AzerothAccordMentorRemoveDialog", { width = w, height = 240 })
	d:SetTitle(L["MEN_REMOVE_TITLE"])
	d.body = Widgets.Text(d.card, "Small", "text-2", "LEFT")
	d.body:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.pad, -64)
	d.body:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -D.pad, -64)
	d.body:SetWordWrap(true)
	d.label = Widgets.Text(d.card, "Small", "text-2", "LEFT")
	d.label:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.pad, -108)
	d.label:SetText(L["MEN_REMOVE_REASON"])
	d.reason = Widgets.EditBox(d.card, { width = w - 2 * D.pad, dense = true, maxLetters = M().REASON_MAX,
		onEnter = function() View:Remove() end })
	d.reason:SetPoint("TOPLEFT", d.label, "BOTTOMLEFT", 0, -4)
	d.status = Widgets.Text(d.card, "Small", "err", "LEFT")
	d.status:SetPoint("TOPLEFT", d.reason, "BOTTOMLEFT", 0, -6)
	d.cancel = Widgets.Button(d.card, { text = L["COPY_CLOSE"], style = "text", dense = true, onClick = function() d:Close() end })
	d.ok = Widgets.Button(d.card, { text = L["MEN_REMOVE"], icon = ns.Assets.ActionIcon("MEN_REMOVE"), style = "filled",
		dense = true, onClick = function() View:Remove() end })
	d:SetActions({ d.cancel, d.ok })
	return d
end

-- An officer pressed Remove on a mentor's row: asks for the message to the player first. Returns the dialog, or nil.
function View:AskRemove(m)
	if not (type(m) == "table" and M().CanRemove(m.guid)) then return nil end
	if not self.remove then self.remove = buildRemove() end
	local d = self.remove
	d.guid = m.guid
	d.body:SetText(L["MEN_REMOVE_BODY"]:format(escape(m.name)))
	d.reason:SetText("")
	d.status:SetText("")
	d:Open()
	return d
end

function View:Remove(reason)
	local d = self.remove
	if not (d and d.guid) then return false, "none" end
	local rec, why = M():Remove(d.guid, reason or d.reason:GetText())
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d.guid = nil
	d:Close()
	return result(true)
end

---------------------------------------------------------------------------------------------------------------------
-- The mode of the Reputation view
---------------------------------------------------------------------------------------------------------------------
function View.ListRows(opts)
	opts = opts or {}
	local needle = opts.search and opts.search ~= "" and Fold(opts.search) or nil
	local out = {}
	for _, m in ipairs(M():List(opts.topic)) do
		if not needle or Fold(m.name):find(needle, 1, true) or Fold(m.main):find(needle, 1, true) then out[#out + 1] = m end
	end
	return out
end

-- The line about the own offer.
function View.OwnText()
	local rec = M():Own()
	if not rec then return L["MEN_NOT_LISTED"] end
	local text = L["MEN_YOURS"]:format(View.TopicsText(rec.topics))
	if rec.note then text = text .. " · " .. escape(rec.note) end
	return text
end

local mode = {}

local function listColumns(f)
	local function muted() return "text-3" end
	return {
		{ id = "name", title = L["MEN_COL_NAME"], flex = 1.1, value = function(m) return m.name end,
			render = function(cell, m, row) ns.ReputationView.RenderName(f.table, 1, cell, m, row) end },
		{ id = "topics", title = L["MEN_COL_TOPICS"], flex = 1.6, token = function() return "text-2" end,
			text = function(m)
				local topics = View.TopicsText(m.topics)
				if m.main ~= m.name then topics = L["MEN_MAIN"]:format(m.main) .. " · " .. topics end
				return topics
			end },
		{ id = "note", title = L["MEN_COL_NOTE"], flex = 1.4, text = function(m) return escape(m.note or "") end, token = muted },
		{ id = "online", title = L["MEN_COL_STATUS"], width = 80, value = function(m) return m.online and 0 or 1 end,
			text = function(m) return L[m.online and "MEN_ONLINE" or "MEN_OFFLINE"] end,
			token = function(m) return m.online and "ok" or "text-3" end },
		{ id = "whisper", title = "", width = 212, sortable = false, text = function() return "" end },
	}
end

local function rowSetup(row)
	row.mark = Widgets.ClassMark(row, 8)
	row.remove = Widgets.Button(row, { text = L["MEN_REMOVE"], style = "outlined", width = 84, height = Widgets.HEIGHT.small,
		onClick = function(b) View:AskRemove(b:GetParent().data) end })
	row.remove:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.remove:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.whisper = Widgets.Button(row, { icon = ns.Assets.ActionIcon("NEW_WHISPER"), text = L["NEW_WHISPER"], style = "tonal", width = 90, height = Widgets.HEIGHT.small,
		onClick = function(b) View:Whisper(b:GetParent().data.guid) end })
	row.whisper:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.whisper:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
end

local function rowUpdate(row, m)
	row.whisper:SetShown(not m.own)
	row.remove:SetShown(M().CanRemove(m.guid))
end

function mode.build(f)
	View.frame = f
	f.own = Widgets.Text(f, "Body", "text-1", "LEFT")
	f.own:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -6)
	f.own:SetPoint("RIGHT", f, "RIGHT", -340, 0)
	f.own:SetWordWrap(false)
	f.offer = Widgets.Button(f, { icon = ns.Assets.ActionIcon("MEN_OFFER"), text = L["MEN_OFFER"], style = "filled", dense = true, onClick = function() View:Offer() end })
	f.offer:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.leave = Widgets.Button(f, { text = L["MEN_LEAVE"], style = "outlined", dense = true, onClick = function() View:Leave() end })
	f.leave:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.edit = Widgets.Button(f, { icon = ns.Assets.ActionIcon("MEN_EDIT"), text = L["MEN_EDIT"], style = "tonal", dense = true, width = 90,
		onClick = function() View:OpenDialog() end })
	f.edit:SetPoint("RIGHT", f.leave, "LEFT", -8, 0)
	f.filter = Widgets.ChipRow(f, function(id)
		View.topic = id ~= "all" and id or nil
		if f.table then f.table.offset = 0 end
		View:Redraw()
	end)
	f.filter:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -44)
	f.filter:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.table = Widgets.DataTable(f, listColumns(f), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 60,
		memory = "mentors.list", rowSetup = rowSetup, rowUpdate = rowUpdate,
		onRowClick = function(m)
			if ns.ReputationView then ns.ReputationView:OpenCard({ guid = m.guid }) end
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOP)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.foot = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 2)
	f.foot:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.foot:SetWordWrap(false)
end

function mode.refresh(f)
	local mine = M():Own() ~= nil
	say(f.own, View.error or View.OwnText(), View.error and "err" or "text-1")
	View.error = nil
	f.offer:SetShown(not mine)
	f.leave:SetShown(mine)
	f.edit:SetShown(mine)
	local chips = { { id = "all", text = L["MEN_ALL"] } }
	for _, id in ipairs(M().TOPICS) do chips[#chips + 1] = { id = id, text = View.TopicText(id) } end
	f.filter:SetItems(chips, View.topic or "all")
	local search = View.search
	local list = View.ListRows({ topic = View.topic, search = search })
	View.shown = list
	f.table:SetEmptyText(L[(View.topic or (search and search ~= "")) and "MEN_NO_MATCH" or "MEN_EMPTY"])
	f.table:SetData(list, true)
	f.foot:SetText(L["MEN_EXPLAIN"])
end

-- The page draws again while it is on screen.
function View:Redraw()
	local f = self.frame
	if f and f:IsVisible() then mode.refresh(f) end
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	if self.frame and self.frame.table then self.frame.table.offset = 0 end
	self:Redraw()
end

-- A page of the Guild destination (M13.7, ui-style §9.11): no longer a mode of the Reputation view.
if ns.Shell then
	ns.Shell:RegisterView("mentors", { label = L["REP_MODE_MENTORS"], order = 32, dest = "guild", search = true,
		visible = function() return M() ~= nil and M().Enabled() end,
		build = function(f)
			mode.build(f)
			f:SetScript("OnShow", function() mode.refresh(f) end)
			mode.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The suggestions (the third tab of the Trials page)
---------------------------------------------------------------------------------------------------------------------
local function line(f, i)
	local row = f.lines[i]
	if row then return row end
	row = CreateFrame("Frame", nil, f)
	row:SetHeight(View.LINE_HEIGHT)
	row.text = Widgets.Text(row, "Body", "text-2", "LEFT")
	row.text:SetPoint("RIGHT", row, "RIGHT", -128, 0)
	row.text:SetWordWrap(false)
	row.whisper = Widgets.Button(row, { icon = ns.Assets.ActionIcon("NEW_WHISPER"), text = L["NEW_WHISPER"], style = "tonal", width = 90, height = Widgets.HEIGHT.small,
		onClick = function(b) View:Whisper(b:GetParent().guid) end })
	row.whisper:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	f.lines[i] = row
	return row
end

local function drawLines(f)
	local list = f.list or {}
	local h = f.area:GetHeight() or 0
	local visible = h >= View.LINE_HEIGHT and floor(h / View.LINE_HEIGHT) or 12
	f.offset = max(0, min(f.offset or 0, max(0, #list - visible)))
	local drawn = max(0, min(visible, #list - f.offset))
	for i = 1, drawn do
		local l = list[f.offset + i]
		local row = line(f, i)
		row.guid = l.guid
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.area, "TOPLEFT", 0, -(i - 1) * View.LINE_HEIGHT)
		row:SetPoint("TOPRIGHT", f.area, "TOPRIGHT", 0, -(i - 1) * View.LINE_HEIGHT)
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", (l.heading or not l.guid) and 4 or 20, 0)
		row.text:SetPoint("RIGHT", row, "RIGHT", -100, 0)
		row.text:SetFontObject(Theme.Font(l.heading and "BodyMedium" or "Body"))
		say(row.text, l.text, l.heading and "text-1" or l.muted and "text-3" or "text-2")
		row.whisper:SetShown(l.guid ~= nil and l.guid ~= ns.Compat.Player.GUID())
		row:Show()
	end
	for i = drawn + 1, #f.lines do f.lines[i]:Hide() end
end

function View.BuildPairs(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.help = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.help:SetPoint("TOPLEFT", f, "TOPLEFT", 4, 0)
	f.help:SetPoint("RIGHT", f, "RIGHT", -230, 0)
	f.help:SetWordWrap(true)
	f.help:SetText(L["MEN_PAIRS_HELP"])
	-- grouped by new member, without columns: a "Sort by" menu (ui-style §9.9)
	f.sort = Widgets.SortMenu(f, { label = L["SORT_BY"], memory = "mentors.pairs", items = {
		{ id = "suggested", text = L["MEN_SORT_SUGGESTED"] }, { id = "name", text = L["MEN_SORT_NAME"] },
		{ id = "joined", text = L["MEN_SORT_JOINED"] } },
		onChange = function()
			if not f.data then return end
			f.offset = 0
			f.list = View.PairLines(f.data, f.search, f.sort:Get())
			drawLines(f)
		end })
	f.sort:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.area = CreateFrame("Frame", nil, f)
	f.area:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	f.area:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.area:SetClipsChildren(true)
	f.area:EnableMouseWheel(true)
	f.area:SetScript("OnMouseWheel", function(_, delta)
		f.offset = max(0, (f.offset or 0) - delta * 3)
		drawLines(f)
	end)
	f.lines = {}
	View.pairs = f
	return f
end

-- Computes and draws the suggestions; returns how many new members there are.
function View.RefreshPairs(f, search)
	local data = M():Pairs()
	f.data, f.search = data, search
	f.list = View.PairLines(data, search, f.sort:Get())
	drawLines(f)
	return #data.rows
end

---------------------------------------------------------------------------------------------------------------------
-- The member card (officers only)
---------------------------------------------------------------------------------------------------------------------
function View.CardSection(e)
	local Mn = M()
	if not (Mn and Mn.CanSeePairs()) or type(e) ~= "table" or type(e.guid) ~= "string" or e.notInGuild then return nil end
	local row, data = Mn:PairsFor(e.guid)
	if not row then return nil end
	local lines = {}
	if data.computing then lines[#lines + 1] = { text = L["MEN_PAIRS_COMPUTING"], muted = true } end
	if #row.mentors == 0 then lines[#lines + 1] = { text = L["MEN_PAIRS_NO_MENTOR"], muted = true } end
	for _, c in ipairs(row.mentors) do
		local guid = c.guid
		lines[#lines + 1] = { text = mentorText(c) }
		if guid ~= ns.Compat.Player.GUID() then
			lines[#lines + 1] = { text = L["MEN_CARD_WHISPER"]:format(escape(c.name)), action = true, button = true, icon = "chat",
				onClick = function() View:Whisper(guid) end }
		end
	end
	return { id = "mentors", title = L["MEN_CARD_TITLE"], lines = lines }
end

if ns.MemberCard then ns.MemberCard.AddSection("mentors", 7.47, View.CardSection) end

if ns.addon then
	ns.addon.MentorsView = View
	if ns.Bus then
		ns.Bus:On("MENTORS_CHANGED", function()
			if ns.MemberCard then ns.MemberCard:Refresh() end
			View:Redraw()
			if ns.OfficersView then ns.OfficersView:Changed() end
			if View.dialog and View.dialog:IsShown() and not View.dialog.joining and not M():Own() then View.dialog:Close() end
		end)
		ns.Bus:On("SOCIAL_UPDATED", function()
			if M() and M().CanSeePairs() and ns.OfficersView then ns.OfficersView:Changed() end
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.topic, View.error = nil, nil
			if View.frame and View.frame.table then View.frame.table.offset = 0 end
			if View.dialog then View.dialog:Close() end
			if View.remove then View.remove.guid = nil View.remove:Close() end
		end)
	end
end
