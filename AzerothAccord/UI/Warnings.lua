-- WarningsView: "Warnings", a page of the officers, the number on the member card and in the Roster (M32.9; SPEC-30 §7.2, §9.1, §9.6, §11;
-- EVT-03, EVT-04, EVT-08, EVT-48 to EVT-51, EVT-54). Lua 5.1. The page is there only while the switch `schedule` is on, on the new sync engine,
-- for officers of the game: a rank that was chosen for the events does not see it. The data: Data/GuildWarnings.lua.
--
-- The register: the warnings of the 180 days, counting ones first by the filter, with who, what, the event, the officer and until when it counts.
-- A row opens what happened, with *Take it back* (why is required; a second click). *Give a warning* opens the form inside the page: the player,
-- and at once the warnings that player has (EVT-48), what, the event (optional), what happened (200 letters), and a second click. When the number
-- and the register do not agree the foot says so and *Put it right* repairs it (EVT-51). Beside the table, the card says what every member sees
-- (one number) and what the warned player reads (EVT-54): never the officer's name, never why it was taken back.
-- The member card has a section for everybody: the number; the player's own card also lists their warnings as their computer received them;
-- an officer's has *Give a warning*. The Roster has a column for it, which the player switches on (UI/RosterModel.lua).
--   View:Open(guid?) (guid: the form for that player)   :SetFilter(id), :Select(id), :Give(), :Send(), :TakeBack(), :Repair(), :Cancel()
--   View.CardSection(entry), View.ErrorText(reason), View.Rows(filter, search)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.WarningsView, ns.modules = View, ns.modules or {}
ns.modules.WarningsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, max, floor = ipairs, math.max, math.floor
local V, Card = ns.ScheduleView, ns.ScheduleCard

View.PAGE = "warnings"
View.SIDE = 250           -- the card beside the table
View.FOOT = 48
View.FULL = 840           -- under it, and in the guild window: no card beside
View.EVENT_DAYS = 14      -- the events the form offers: those of the last two weeks
View.filter = "counting"
View.mode = "list"        -- "list" | "give"
View.selected = nil       -- the id of the chosen warning
View.said = nil           -- { text, token }
View.draft = nil          -- the form: { char, kind, event, text }
View.why = ""             -- what is typed to take one back

local escape = V.Escape
local function GW() return ns.GuildWarnings end
local function shown() return View.holder ~= nil and View.holder:IsVisible() and GW().CanSee() end
local function redraw() if shown() then ns.OfficersView:Redraw() end end
local function say(text, token) View.said = text and { text = text, token = token or "text-2" } or nil end
local function name(guid) local n, class = V.Who(guid) return escape(n), class end

-- The words of a reason of Data/GuildWarnings.lua.
local ERRORS = { player = "WRN_ERR_PLAYER", kind = "WRN_ERR_KIND", ["text"] = "WRN_ERR_TEXT", why = "WRN_ERR_WHY", event = "WRN_ERR_EVENT",
	authority = "WRN_ERR_AUTHORITY", back = "WRN_ERR_BACK", missing = "WRN_ERR_MISSING", mark = "WRN_ERR_MARK",
	off = "WRN_ERR_NOTNOW", demo = "WRN_ERR_NOTNOW", guild = "WRN_ERR_NOTNOW", roster = "WRN_ERR_NOTNOW" }
-- locale-key: WRN_ERR_PLAYER WRN_ERR_KIND WRN_ERR_TEXT WRN_ERR_WHY WRN_ERR_EVENT WRN_ERR_AUTHORITY WRN_ERR_BACK WRN_ERR_MISSING WRN_ERR_MARK WRN_ERR_NOTNOW
function View.ErrorText(why)
	local key = ERRORS[why]
	return key and L[key] or L["WRN_ERR_OTHER"]:format(tostring(why))
end

-- locale-key: WRN_KIND_N WRN_KIND_L WRN_KIND_B WRN_KIND_O
function View.KindText(k) return L[GW().WORDS[k] or "WRN_KIND_O"] end
local function canSend(d) return d ~= nil and d.char ~= nil and d.kind ~= nil and (d.text or ""):find("%S") ~= nil end
local function eventText(ev) return ev and escape(ev.title) .. ", " .. ns.Dates.UtcDay(ev.start) or "" end

---------------------------------------------------------------------------------------------------------------------
-- What the officer does
---------------------------------------------------------------------------------------------------------------------
function View:Open(guid)
	if not GW().CanSee() then return false end
	self.said = nil
	if guid then self:Give(guid) else self.mode = "list" end
	return ns.OfficersView:OpenPage(View.PAGE)
end

function View:SetFilter(id) if self.filter ~= id then self.filter = id redraw() end end

local function disarm() View.confirmArm = nil end

function View:Select(id)
	disarm()
	if self.selected ~= id then self.selected, self.why = id, "" if self.holder then self.holder.why:SetText("") end end
	say(nil)
	redraw()
end

function View:Give(guid)
	disarm()
	self.mode, self.draft = "give", { char = guid, kind = nil, event = nil, text = "" }
	say(nil)
	if self.holder then self.holder.text:SetText("") end
	redraw()
end

function View:Cancel()
	disarm()
	self.mode, self.draft = "list", nil
	say(nil)
	redraw()
end

-- EVT-48: the button asks for a second click (Widgets.Button `confirm`); this is the second.
function View:Send()
	local d = self.draft
	if not d then return false end
	if not Widgets.Confirmed(View, "send") then   -- the first click arms it: the button says Confirm
		say(L["WRN_FORM_ARMED"], "warn")
		redraw()
		return false, "armed"
	end
	local rec, why, more = GW():Give(d.char, d.kind, d.text, d.event)
	if not rec then
		say(View.ErrorText(why), "warn")
		redraw()
		return false, why
	end
	self.mode, self.draft, self.selected, self.filter = "list", nil, rec.id, "all"
	say(why == "mark" and View.ErrorText("mark") or L["WRN_GIVEN"], why == "mark" and "warn" or "ok")
	redraw()
	return true, why, more
end

function View:TakeBack()
	local id = self.selected
	if not id then return false end
	if not Widgets.Confirmed(View, "back:" .. id) then
		say(L["WRN_BACK_ARMED"], "warn")
		redraw()
		return false, "armed"
	end
	local rec, why = GW():TakeBack(id, self.why)
	if not rec then
		say(View.ErrorText(why), "warn")
		redraw()
		return false, why
	end
	self.why = ""
	if self.holder then self.holder.why:SetText("") end
	say(L["WRN_TAKEN"], "ok")
	redraw()
	return true
end

function View:Repair()
	local n = GW():Repair()
	say(L["WRN_REPAIRED"]:format(n), n > 0 and "ok" or "warn")
	redraw()
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------------------------------------------------
-- The register as the filter and the search of the page want it, with the counts of the three filters.
function View.Rows(filter, search)
	local rows, counts = {}, { counting = 0, back = 0, all = 0 }
	local needle = ns.Normalize.Fold(search or "")
	for _, x in ipairs(GW():List()) do
		local n, class = name(x.char)
		local who = name(x.officer)
		x.name, x.classFile, x.officerName = n, class, who
		x.kindText, x.eventText = View.KindText(x.kind), eventText(x.event)
		if needle == "" or ns.Normalize.Fold(n):find(needle, 1, true) or ns.Normalize.Fold(x.text):find(needle, 1, true) then
			counts.all = counts.all + 1
			if x.counting then counts.counting = counts.counting + 1 end
			if x.back then counts.back = counts.back + 1 end
			if filter == "all" or filter == "counting" and x.counting or filter == "back" and x.back then rows[#rows + 1] = x end
		end
	end
	return rows, counts
end

local function columns(narrow)
	local out = {
		{ id = "name", title = L["WRN_COL_PLAYER"], flex = 1, minWidth = 110, text = function(r) return r.name end, value = function(r) return r.name end,
			render = function(cell, r) Widgets.PaintName(cell, r.classFile) cell:SetText(r.name) end },
		{ id = "what", title = L["WRN_COL_WHAT"], flex = 1.1, text = function(r) return r.kindText end },
	}
	if not narrow then
		out[#out + 1] = { id = "event", title = L["WRN_COL_EVENT"], flex = 1.3, text = function(r) return r.eventText end, token = function() return "text-2" end }
		out[#out + 1] = { id = "officer", title = L["WRN_COL_OFFICER"], flex = 0.8, text = function(r) return r.officerName end, token = function() return "text-2" end }
	end
	out[#out + 1] = { id = "till", title = L["WRN_COL_UNTIL"], width = 118, mono = true, value = function(r) return r.till or 0 end,
		text = function(r) return r.back and L["WRN_TAKEN_BACK"] or r.till and ns.Dates.Day(r.till) or "" end,
		render = function(cell, r)
			if r.back then V.Marked(cell, nil, L["WRN_TAKEN_BACK"], "text-3")
			elseif not r.counting then V.Marked(cell, "warning", r.till and ns.Dates.Day(r.till) or "", "warn")
			else V.Marked(cell, nil, ns.Dates.Day(r.till), "text-1") end
		end }
	return out
end

function View.Tip(r)
	local out = { r.name }
	out[#out + 1] = { text = r.kindText .. (r.event and V.SEP .. r.eventText or ""), token = "text-1" }
	out[#out + 1] = { text = escape(r.text), token = "text-2" }
	out[#out + 1] = { text = L["WRN_BY"]:format(r.officerName, ns.Dates.Time(r.at)), token = "text-3" }
	if r.back then out[#out + 1] = { text = L["WRN_BACK_LINE"]:format(name(r.backBy), ns.Dates.Time(r.backAt), escape(r.why)), token = "text-2" }
	elseif not r.counting then out[#out + 1] = { text = L["WRN_NO_MARK"], token = "warn" } end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The member card (EVT-50, EVT-54): the number for everybody; the own warnings on the own card; the button for officers
---------------------------------------------------------------------------------------------------------------------
local function own(guid)
	if guid == ns.Compat.Player.GUID() then return true end
	return ns.Accounts ~= nil and ns.Accounts:OwnGUIDs()[guid] == true
end

function View.CardSection(e)
	local G = GW()
	if not (G and G.Enabled()) or type(e) ~= "table" or type(e.guid) ~= "string" or e.notInGuild then return nil end
	local n = G.Count(e.guid)
	local lines = { { text = L["WRN_CARD_COUNT"]:format(n), tip = { L["WRN_NUMBER"], L["WRN_SIDE_ALL_TEXT"] } } }
	if own(e.guid) then
		for _, w in ipairs(G:Mine()) do
			lines[#lines + 1] = { text = View.KindText(w.kind) .. (w.event and V.SEP .. eventText(w.event) or "") .. V.SEP .. ns.Dates.Day(w.at) }
			lines[#lines + 1] = { text = escape(w.text), muted = true }
			lines[#lines + 1] = { text = w.back and L["WRN_TAKEN_BACK"] or L["WRN_CARD_UNTIL"]:format(ns.Dates.Day(w.till)), muted = true }
		end
	end
	if G.CanSee() and ns.Roster and ns.Roster:ByGUID(e.guid) then
		local guid = e.guid
		lines[#lines + 1] = { text = L["WRN_GIVE"], action = true, button = true, icon = ns.Assets.ActionIcon("WRN_GIVE"), onClick = function() View:Open(guid) end }
	end
	return { id = "warnings", title = L["WRN_NUMBER"], count = n > 0 and n or nil, lines = lines }
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function line(parent, font, token, wrap)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap(wrap == true)
	fs.tipsWhenCut = wrap ~= true or nil
	return fs
end

local function build(f)
	View.holder = f
	f.main = Widgets.Card(f, {})
	-- the list
	f.filters = Widgets.Segmented(f.main, { { id = "counting", text = L["WRN_COUNTING"]:format(0) }, { id = "back", text = L["WRN_BACK_FILTER"]:format(0) },
		{ id = "all", text = L["WRN_ALL"]:format(0) } }, function(id) View:SetFilter(id) end)
	f.give = Widgets.Button(f.main, { icon = ns.Assets.ActionIcon("WRN_GIVE"), text = L["WRN_GIVE"], style = "filled", dense = true, onClick = function() View:Give(nil) end })
	f.table = Widgets.DataTable(f.main, columns(false), { rowHeight = 34, pool = 10, maxPool = 40, memory = "officers.warnings", sort = { id = "till", desc = true },
		emptyIcon = "warning", emptyText = L["WRN_EMPTY"], rowTip = View.Tip, member = function(r) return r.char end,
		onRowClick = function(r) View:Select(r.id) end, isSelected = function(r) return r.id == View.selected end })
	f.detail = CreateFrame("Frame", nil, f.main)
	f.dHead = line(f.detail, "BodyMedium", "text-1")
	f.dBy = line(f.detail, "Small", "text-3")
	f.dText = line(f.detail, "Body", "text-1", true)
	f.dBack = line(f.detail, "Small", "text-2", true)
	f.why = Widgets.EditBox(f.detail, { width = 260, height = 32, placeholder = L["WRN_WHY_HINT"], maxLetters = 100, onChange = function(v) if v ~= View.why then disarm() end View.why = v end })
	f.takeBack = Widgets.Button(f.detail, { text = L["WRN_TAKE_BACK"], style = "outlined", dense = true, confirm = true, onClick = function() View:TakeBack() end })
	-- the form
	f.pick = Widgets.Select(f.main, { width = 260, filter = true, filterHint = L["WRN_FORM_PICK"], placeholder = L["WRN_FORM_PICK"],
		onSelect = function(id) if not View.painting and View.draft then View.draft.char = id disarm() say(nil) redraw() end end })
	f.has = line(f.main, "Small", "text-2", true)
	f.kinds = Widgets.Select(f.main, { width = 260, placeholder = L["WRN_FORM_KIND"],
		onSelect = function(id) if not View.painting and View.draft then View.draft.kind = id disarm() say(nil) redraw() end end })
	f.event = Widgets.Select(f.main, { width = 300, onSelect = function(id) if not View.painting and View.draft then View.draft.event = id ~= "" and id or nil end end })
	f.text = Widgets.EditBox(f.main, { width = 400, height = 32, placeholder = L["WRN_FORM_TEXT_HINT"], maxLetters = 200,
		onChange = function(v) if View.draft then if v ~= View.draft.text then disarm() f.send:SetLabel(L["WRN_FORM_SEND"]) end View.draft.text = v f.send:SetEnabled(canSend(View.draft)) Widgets.Say(f.letters, L["WRN_LETTERS"]:format(ns.Normalize.Utf8Len(v), 200), "text-3") end end })
	f.letters = line(f.main, "Small", "text-3")
	f.privacy = line(f.main, "Small", "text-3", true)
	f.cancel = Widgets.Button(f.main, { text = L["WRN_CANCEL"], style = "outlined", dense = true, onClick = function() View:Cancel() end })
	f.send = Widgets.Button(f.main, { icon = ns.Assets.ActionIcon("WRN_GIVE"), text = L["WRN_FORM_SEND"], style = "filled", dense = true, confirm = true, onClick = function() View:Send() end })
	-- the foot
	f.say = line(f.main, "Small", "text-3", true)
	f.repair = Widgets.Button(f.main, { text = L["WRN_REPAIR"], style = "tonal", dense = true, onClick = function() View:Repair() end })
	-- the card beside: what every member sees, what the warned player reads
	local c = Card.Scroller(f)
	f.side = c
	c.head1 = line(c.page, "Eyebrow", "accent-text")
	c.who = line(c.page, "H2", "text-1")
	c.count = line(c.page, "Body", "text-1")
	c.text1 = line(c.page, "Small", "text-2", true)
	c.line = Widgets.Divider(c.page)
	c.head2 = line(c.page, "Eyebrow", "accent-text")
	c.what = line(c.page, "BodyMedium", "text-1", true)
	c.body = line(c.page, "Body", "text-1", true)
	c.text2 = line(c.page, "Small", "text-2", true)
	f:HookScript("OnSizeChanged", function() if f:IsVisible() then redraw() end end)
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
local function put(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(width) end
end
local function high(fs) return max(14, fs:GetStringHeight() or 0) end
local function narrowOf(f) return V.Narrow(f:GetWidth()) or (f:GetWidth() or 0) > 0 and f:GetWidth() < View.FULL end

-- The card beside: the player of the chosen warning (or of the form), the number, and what that player reads of it.
local function drawSide(c, row, guid)
	local W = View.SIDE - 2 * V.PAD
	c.page:SetWidth(W)
	c.head1:SetText(L["WRN_SIDE_ALL"])
	put(c.head1, c.page, 0, 0, W)
	local y = 24
	c.who:SetShown(guid ~= nil)
	c.count:SetShown(guid ~= nil)
	if guid then
		local n, class = name(guid)
		c.who:SetText(n)
		Widgets.PaintName(c.who, class)
		put(c.who, c.page, 0, y, W)
		c.count:SetText(L["WRN_CARD_COUNT"]:format(GW().Count(guid)))
		put(c.count, c.page, 0, y + 30, W)
		y = y + 56
	end
	c.text1:SetText(L["WRN_SIDE_ALL_TEXT"])
	put(c.text1, c.page, 0, y, W)
	y = y + high(c.text1) + 14
	local some = row ~= nil
	for _, r in ipairs({ c.line, c.head2, c.what, c.body, c.text2 }) do r:SetShown(some) end
	if some then
		put(c.line, c.page, 0, y, W)
		c.head2:SetText(L["WRN_SIDE_ONE"]:format(row.name))
		put(c.head2, c.page, 0, y + 12, W)
		c.what:SetText(row.kindText .. (row.event and ", " .. row.eventText or "") .. V.SEP .. ns.Dates.Day(row.at))
		put(c.what, c.page, 0, y + 36, W)
		y = y + 36 + high(c.what) + 4
		c.body:SetText(escape(row.text))
		put(c.body, c.page, 0, y, W)
		y = y + high(c.body) + 10
		c.text2:SetText(row.back and L["WRN_SIDE_ONE_BACK"] or L["WRN_SIDE_ONE_TEXT"]:format(row.till and ns.Dates.Day(row.till) or "?"))
		put(c.text2, c.page, 0, y, W)
		y = y + high(c.text2)
	end
	c:Fit(y)
end

-- The events the form offers: none, the ones of the last two weeks that have begun, and the evenings whose attendance is kept.
local function eventChoices()
	local out, seen, from = { { id = "", text = L["WRN_NO_EVENT"] } }, {}, ns.Calendar.RealmNow() - View.EVENT_DAYS * 86400
	for _, x in ipairs(ns.GuildEvents:Events()) do
		local e = x.event
		if e.s >= from and e.s <= ns.Calendar.RealmNow() and e.st ~= "x" then seen[x.key] = true out[#out + 1] = { id = x.key, text = ns.Dates.UtcDay(e.s) .. " " .. escape(e.n), start = e.s } end
	end
	for _, x in ipairs(ns.GuildEventLog:Evenings()) do
		if not seen[x.key] and x.start >= from then seen[x.key] = true out[#out + 1] = { id = x.key, text = ns.Dates.UtcDay(x.start) .. " " .. escape(x.title), start = x.start } end
	end
	table.sort(out, function(a, b) if (a.start or 2 ^ 40) ~= (b.start or 2 ^ 40) then return (a.start or 2 ^ 40) > (b.start or 2 ^ 40) end return a.id < b.id end)
	return out
end

local function playerChoices()
	local out = {}
	for _, m in ipairs(ns.Roster:Members()) do
		if m.guid then out[#out + 1] = { id = m.guid, text = m.short or m.name or "?", classFile = m.classFile } end
	end
	table.sort(out, function(a, b) return a.text < b.text end)
	return out
end

-- EVT-48: the warnings the player has, before anything else of the form.
function View.HasText(guid)
	if not guid then return L["WRN_FORM_FIRST"] end
	local list, counting = GW():Of(guid), 0
	if #list == 0 then return L["WRN_FORM_NONE"] end
	local out = {}
	for _, x in ipairs(list) do
		if x.counting then counting = counting + 1 end
		if #out < 4 then
			out[#out + 1] = View.KindText(x.kind) .. (x.event and ", " .. eventText(x.event) or "") .. V.SEP .. ns.Dates.Day(x.at)
				.. V.SEP .. (x.back and L["WRN_TAKEN_BACK"] or x.counting and L["WRN_CARD_UNTIL"]:format(ns.Dates.Day(x.till)) or L["WRN_NO_MARK"])
		end
	end
	return L["WRN_FORM_HAS"]:format(GW().Count(guid), #list) .. "\n" .. table.concat(out, "\n")
end

local function hideAll(f, list) for _, r in ipairs(list) do r:Hide() end end

local function foot(f, W, buttons, words, token)
	Widgets.Say(f.say, words, token)
	local room, height = 0, View.FOOT
	for _, b in ipairs(buttons) do room = room + (b:GetWidth() or 90) + 8 end
	f.say:ClearAllPoints()
	if W - room < 240 and #buttons > 0 then   -- the words above the buttons
		f.say:SetPoint("BOTTOMLEFT", f.main, "BOTTOMLEFT", V.PAD, 52)
		f.say:SetWidth(W)
		height = 52 + high(f.say) + 8
	else
		f.say:SetPoint("LEFT", f.main, "BOTTOMLEFT", V.PAD, 26)
		f.say:SetWidth(max(60, W - room))
	end
	local last
	for i = #buttons, 1, -1 do
		buttons[i]:ClearAllPoints()
		if last then buttons[i]:SetPoint("RIGHT", last, "LEFT", -8, 0) else buttons[i]:SetPoint("RIGHT", f.main, "BOTTOMRIGHT", -V.PAD, 26) end
		last = buttons[i]
	end
	return height
end

local function drawForm(f, W)
	local d = View.draft
	View.painting = true
	if not d.char then f.pick.value = nil end   -- a new form starts empty
	if not d.kind then f.kinds.value = nil end
	f.pick:SetChoices(playerChoices())
	if d.char then f.pick:Select(d.char, true) end
	f.event:SetChoices(eventChoices())
	f.event:Select(d.event or "", true)
	local kinds = {}
	for i, k in ipairs(GW().KINDS) do kinds[i] = { id = k, text = View.KindText(k) } end
	f.kinds:SetChoices(kinds)
	f.kinds:Select(d.kind, true)
	View.painting = nil
	local x, y = V.PAD, V.PAD
	put(f.pick, f.main, x, y, math.min(260, W))
	y = y + 40
	f.has:SetText(View.HasText(d.char))
	put(f.has, f.main, x, y, W)
	y = y + high(f.has) + 14
	put(f.kinds, f.main, x, y, math.min(260, W))
	y = y + 42
	put(f.event, f.main, x, y, math.min(300, W))
	y = y + 42
	put(f.text, f.main, x, y, W)
	y = y + 38
	Widgets.Say(f.letters, L["WRN_LETTERS"]:format(ns.Normalize.Utf8Len(d.text or ""), 200), "text-3")
	put(f.letters, f.main, x, y, W)
	y = y + 20
	f.privacy:SetText(L["WRN_FORM_PRIVACY"])
	put(f.privacy, f.main, x, y, W)
	f.send:SetEnabled(canSend(d))
	f.send:SetLabel(L[Widgets.IsArmed(View, "send") and "CONFIRM_BUTTON" or "WRN_FORM_SEND"])
	local said = View.said
	return foot(f, W, { f.cancel, f.send }, said and said.text or L["WRN_FORM_ASK"], said and said.token or "text-3")
end

local function drawList(f, page, W, narrow)
	local rows, counts = View.Rows(View.filter, page.search)
	f.filters:SetItemText("counting", L["WRN_COUNTING"]:format(counts.counting))
	f.filters:SetItemText("back", L["WRN_BACK_FILTER"]:format(counts.back))
	f.filters:SetItemText("all", L["WRN_ALL"]:format(counts.all))
	f.filters:Select(View.filter)
	local top = V.PAD + Widgets.Flow(f.main, { f.filters, f.give }, W, 32, 8, V.PAD, V.PAD) + 8
	if f.narrow ~= narrow then f.narrow = narrow f.table:SetColumns(columns(narrow)) end
	f.table:SetEmptyText(L[counts.all == 0 and "WRN_EMPTY" or "WRN_EMPTY_FILTER"])
	local chosen
	for _, r in ipairs(rows) do if r.id == View.selected then chosen = r end end
	if not chosen then
		for _, x in ipairs(View.Rows("all", "")) do if x.id == View.selected then chosen = x end end
	end
	if not chosen then View.selected = nil end
	View.rows, View.row = rows, chosen
	-- the foot: what was done, or what does not agree, or the rule
	local disagree = GW():Disagree()
	local buttons = {}
	f.repair:SetShown(#disagree > 0)
	if #disagree > 0 then buttons[1] = f.repair end
	local words, token = L["WRN_FOOT"]:format(GW().CountDays(), ns.GuildEventLog.DAYS), "text-3"
	if View.said then words, token = View.said.text, View.said.token
	elseif #disagree > 0 then words, token = L["WRN_DISAGREE"]:format(#disagree), "warn" end
	local height = foot(f, W, buttons, words, token)
	-- what happened, under the table
	local dh = 0
	f.detail:SetShown(chosen ~= nil)
	if chosen then
		f.dHead:SetText(chosen.name .. " · " .. chosen.kindText .. (chosen.event and ", " .. chosen.eventText or ""))
		put(f.dHead, f.detail, 0, 0, W)
		f.dBy:SetText(L["WRN_BY"]:format(chosen.officerName, ns.Dates.Time(chosen.at)))
		put(f.dBy, f.detail, 0, 22, W)
		f.dText:SetText(escape(chosen.text))
		put(f.dText, f.detail, 0, 42, W)
		dh = 42 + high(f.dText) + 10
		f.dBack:SetShown(chosen.back or not chosen.counting)
		f.why:SetShown(not chosen.back)
		f.takeBack:SetShown(not chosen.back)
		if chosen.back then
			f.dBack:SetText(L["WRN_BACK_LINE"]:format(name(chosen.backBy), ns.Dates.Time(chosen.backAt), escape(chosen.why)))
			put(f.dBack, f.detail, 0, dh, W)
			dh = dh + high(f.dBack) + 6
		else
			if not chosen.counting then
				f.dBack:SetText(L["WRN_NO_MARK"])
				put(f.dBack, f.detail, 0, dh, W)
				dh = dh + high(f.dBack) + 6
			end
			f.takeBack:SetLabel(L[Widgets.IsArmed(View, "back:" .. chosen.id) and "CONFIRM_BUTTON" or "WRN_TAKE_BACK"])
			local wide = math.min(260, W - (f.takeBack:GetWidth() or 110) - 8)
			put(f.why, f.detail, 0, dh, max(120, wide))
			f.takeBack:ClearAllPoints()
			f.takeBack:SetPoint("LEFT", f.why, "RIGHT", 8, 0)
			dh = dh + 40
		end
		f.detail:ClearAllPoints()
		f.detail:SetPoint("BOTTOMLEFT", f.main, "BOTTOMLEFT", V.PAD, height)
		f.detail:SetSize(W, dh)
		dh = dh + 12
	end
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.main, "TOPLEFT", V.PAD, -top)
	f.table:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -V.PAD, height + dh)
	f.table:SetData(rows, true)
	return chosen
end

local function refresh(f, page)
	local width = f:GetWidth() or 0
	local narrow = narrowOf(f)
	if width < 100 then width = 900 end
	local side = not narrow
	f.side:SetShown(side)
	f.side:ClearAllPoints()
	f.side:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.side:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.side:SetWidth(View.SIDE)
	f.main:ClearAllPoints()
	f.main:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", side and -(View.SIDE + V.GAP) or 0, 0)
	local W = width - (side and View.SIDE + V.GAP or 0) - 2 * V.PAD
	local give = View.mode == "give" and View.draft ~= nil
	if not give then View.mode, View.draft = "list", nil end
	for _, r in ipairs({ f.filters, f.give, f.table, f.detail, f.repair }) do r:SetShown(not give) end
	for _, r in ipairs({ f.pick, f.has, f.kinds, f.event, f.text, f.letters, f.privacy, f.cancel, f.send }) do r:SetShown(give) end
	local chosen
	if give then
		hideAll(f, { f.detail })
		drawForm(f, W)
	else
		chosen = drawList(f, page, W, narrow)
	end
	if side then drawSide(f.side, chosen, give and View.draft.char or chosen and chosen.char or nil) end
end

if ns.OfficersView then
	ns.OfficersView.AddPage(View.PAGE, { label = L["OFF_PAGE_WARNINGS"], order = 33, build = build, refresh = refresh,
		visible = function() return ns.GuildWarnings ~= nil and GW().CanSee() end })
end

if ns.MemberCard then ns.MemberCard.AddSection("warnings", 7.6, View.CardSection) end

if ns.addon then
	ns.addon.WarningsView = View
	if ns.Bus then
		for _, event in ipairs({ "GUILD_WARNINGS_CHANGED", "GUILD_EVENTS_CHANGED", "RECORD_STATE_CHANGED" }) do
			ns.Bus:On(event, function() if shown() then ns.OfficersView:Changed() end end)
		end
		ns.Bus:On("GUILD_CHANGED", function() View.selected, View.draft, View.mode, View.said, View.rows, View.row = nil, nil, "list", nil, nil, nil end)
		ns.Bus:On("OFFICER_PURGED", function() View.selected, View.draft, View.mode, View.said, View.rows, View.row = nil, nil, "list", nil, nil, nil end)
	end
end
