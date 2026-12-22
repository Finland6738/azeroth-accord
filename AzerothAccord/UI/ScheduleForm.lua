-- ScheduleForm: the form of a guild event, a state of the page Schedule (M32.5; SPEC-30 §3.1, §3.3, §9.4, §9.7, §9.8; EVT-17, EVT-18). Lua 5.1.
-- UI/Schedule.lua draws it in place of the list and the card, only while the switch `schedule` is on (off until M32.7).
--
-- Three cards: What (title, type, activity, where, handbook pages, description), When (day, start in realm time, how long, when the sign-ups
-- close), Who (places, level, rank, places for each role, what happens when it is full, what the members will see). In a narrow page (the panel
-- of the guild window, or under TWO points) they stand one under the other. At the foot: the first thing that is wrong or the hint, Cancel and
-- Publish (Save when an event is changed).
--
-- What the player has typed is the DRAFT (UI/ScheduleFormModel.lua): it stays when the guild's data change, when a save is refused and while the
-- page is drawn again. Nothing is sent before Publish or Save, and the limits are the data module's: this page writes its reason next to the
-- field. Tab goes through the boxes, Enter publishes (Widgets.FormKeys).
--   Form:Open{ mode = "new" | "edit" | "duplicate", kind?, key?, draft? } -> true | false, reason       Form:Leave() asks before it drops what was written
--   Form:Submit(), Form:Close(); .draft (the form is open while it is not nil); :Draw(page)
-- M32.11: `draft` is one that FM.FromRaidHelper made from the paste of an export (title, time and what was said on Discord, SPEC-30 §10.2).
-- M32.10: Form:Open{ mode = "template", id? | key? } and { mode = "repeat", id? } draw the same form on the page Templates and repeats
-- (UI/Repeats.lua): a template has no day and may have no start; a repeat has its first day, how often, how many days ahead, its last day.
local ADDON_NAME, ns = ...
ns = ns or {}
local Form = {}
ns.ScheduleForm, ns.modules = Form, ns.modules or {}
ns.modules.ScheduleForm = Form

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, tostring, max, min, floor = ipairs, pairs, tostring, math.max, math.min, math.floor
local V, FM = ns.ScheduleView, ns.ScheduleFormModel

Form.TWO = 760            -- from this width of the page the cards stand in two columns
Form.PAD, Form.GAP = 16, 12
Form.FOOT = 56            -- the bar at the foot
Form.HEAD = 40
Form.draft = nil          -- the draft; the form is open while there is one
Form.TITLES = { template = { "RPTF_NEW_TEMPLATE", "RPTF_EDIT_TEMPLATE" }, ["repeat"] = { "RPTF_NEW_REPEAT", "RPTF_EDIT_REPEAT" } }
Form.from = nil           -- the card that was open before the form (the key of an event), or nil: the list

local function GE() return ns.GuildEvents end
local escape = V.Escape
local function R() return ns.RepeatsView end
-- The page the form is drawn on: Templates and repeats for a template or a repeat (M32.10), else Schedule.
local function redraw()
	if FM.IsPlan(Form.draft) then if R() then R():Draw() end else V:Draw() end
end
Form.Redraw = redraw

---------------------------------------------------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------------------------------------------------
-- `spec`: { mode = "new", kind = "o" | "m" } (the first kind that this player may make when it is left out), or { mode = "edit" | "duplicate", key }.
function Form:Open(spec)
	if not V.Enabled() or not ns.Shell then return false, "off" end
	spec = spec or {}
	local draft
	if spec.mode == "template" or spec.mode == "repeat" then   -- M32.10: on the page Templates and repeats
		if not FM.CanPlan() then return false, "authority" end
		local d, why
		if spec.mode == "template" then
			if spec.id then d, why = FM.FromTemplate(spec.id) else d = FM.NewTemplate(spec.key) end
		elseif spec.id then d, why = FM.FromRepeat(spec.id)
		else d = FM.NewRepeat() end
		if not d then return false, why end
		self.draft, self.said, self.from = d, nil, spec.key and { key = spec.key } or nil
		ns.Shell:OpenView("repeats")
		if R() then R():Refresh() end
		return true
	elseif spec.mode == "edit" or spec.mode == "duplicate" then
		local key = spec.key or V.key
		local d, why = FM.FromEvent(key, spec.mode)
		if not d then return false, why end
		if spec.mode == "edit" and not GE().CanEdit(key) then return false, "authority" end
		if spec.mode == "duplicate" then   -- a copy is made by who may make one of that kind
			local kinds = FM.Kinds()
			local ok = false
			for _, k in ipairs(kinds) do if k == d.kind then ok = true end end
			if not ok then
				if #kinds == 0 then return false, "authority" end
				FM.SetKind(d, kinds[1])
			end
		end
		draft, self.from = d, key
	else
		local kinds = FM.Kinds()
		if #kinds == 0 then return false, "authority" end
		local kind = kinds[1]
		for _, k in ipairs(kinds) do if k == spec.kind then kind = k end end
		draft, self.from = spec.draft or FM.New(kind), V.key
	end
	self.draft, self.said = draft, nil
	ns.Shell:OpenView("schedule")
	V:Refresh()
	return true
end

-- Drops the draft and goes back to what was there: the card of the event, or the list.
function Form:Close()
	local plan = FM.IsPlan(self.draft)
	self.draft, self.said = nil, nil
	local key = self.from
	self.from = nil
	if type(key) == "table" then return V:Open(key.key) end   -- a template made from the card of an event: back to that card
	if plan then if R() then R():ShowList() end return end
	if key and GE():Event(key) then V:ShowEvent(key) else V:ShowList() end
end

-- Back: what was written is asked about first.
function Form:Leave()
	local d = self.draft
	if not d then return end
	if not d.touched then return self:Close() end
	ns.ScheduleDialogs:Ask({ title = L["EVTF_ASK_LEAVE"], text = L["EVTF_ASK_LEAVE_TEXT"], confirm = L["EVTF_LEAVE"], keep = L["EVTF_KEEP_WRITING"],
		onConfirm = function() Form:Close() end })
end

-- Publish or Save. A refusal leaves the draft as it is and says why next to the field.
function Form:Submit()
	local d = self.draft
	if not d then return false end
	d.tried, d.refused = true, nil
	local r = FM.Submit(d)
	if r.rec and FM.IsPlan(d) then
		local from = self.from
		self.draft, self.from = nil, nil
		if type(from) == "table" then   -- back to the card it was made from
			V:Open(from.key)
			ns.ScheduleCard.done = { text = L["RPTF_SAVED_TEMPLATE"], token = "ok" }
			V:Draw()
		elseif R() then R():Saved(r.id) end
		return true, r.id
	end
	if r.rec then
		local mode = d.mode
		self.draft, self.from = nil, nil
		V:Open(r.key)
		ns.ScheduleCard.done = { text = L[mode == "edit" and "EVTF_SAVED" or "EVTF_PUBLISHED"], token = "ok" }
		if r.discord ~= nil then   -- M32.11: the paste of Raid-Helper
			ns.ScheduleCard.done = r.discord and { text = L["EVTD_PUBLISHED"]:format(d.discord.n), token = "ok" } or { text = L["EVTD_NOT_KEPT"], token = "warn" }
		end
		V:Draw()
		return true, r.key
	end
	d.refused = { why = r.why, field = r.field, text = r.text, soon = r.soon }
	redraw()
	return false, r.why
end

-- A change by the player: the refusal is old now, and the page says what is wrong from the first try on.
local function touch(d)
	d.touched, d.refused = true, nil
	redraw()
end
function Form:Touch() if self.draft and not self.painting then touch(self.draft) end end

-- The first field that is wrong, and its words, as the page shows them now: { field, text, soon } or nil.
function Form.Problem()
	local d = Form.draft
	if not d then return nil end
	if d.refused then return { field = d.refused.field, text = d.refused.text, soon = d.refused.soon, why = d.refused.why } end
	if not d.tried then return nil end
	local field = FM.Problem(d)
	if not field then return nil end
	local text, soon = FM.Text(field, d)
	return { field = field, text = text, soon = soon }
end

-- Opens the group finder's form with what this draft says (a start too near: the group finder is the answer).
function Form:Group()
	local d = self.draft
	if not d then return end
	local f = FM.Parse(d)
	local e = f or { c = d.category, i = d.inst, w = d.where }
	local ok = ns.GroupsView and ns.GroupsView:Compose(FM.Group(e))
	if not ok then self.said = { text = L["EVT_ERR_OTHER"], token = "warn" } redraw() end
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function put(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(width) end
end

local function text(parent, font, token, wrap)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap(wrap == true)
	fs.tipsWhenCut = wrap ~= true or nil
	return fs
end

local function labelled(card, key)
	local fs = text(card, "Small", "text-2")
	fs:SetText(L[key])
	return fs
end

-- A field: { label, ctl, h = the height of the control }; `name` the reason it shows, `row` where it stands.
local function field(c, name, key, ctl, h)
	local fld = { name = name, label = key and labelled(c, key) or nil, ctl = ctl, h = h or 32 }
	c.fields[name] = fld
	return fld
end

local function card(page, key)
	local c = Widgets.Card(page, {})
	c.fields, c.errs = {}, {}
	c.head = Widgets.Text(c, "BodyMedium", "text-1", "LEFT")
	c.head:SetText(L[key])
	return c
end

local function edit(c, name, key, opts)
	opts = opts or {}
	local d = opts.write
	local box = Widgets.EditBox(c, { width = 100, height = 32, maxLetters = opts.maxLetters, placeholder = opts.placeholder,
		onChange = function(value, user) if user and not Form.painting and Form.draft then d(Form.draft, value) Form:Touch() end end })
	if opts.tip then Widgets.Tooltip.Attach(box, { L[key], { text = L[opts.tip], token = "text-2" } }, "BOTTOM") end
	return field(c, name, key, box)
end

local function pick(c, name, key, choices, onSelect)
	local sel = Widgets.Select(c, { width = 160, choices = choices, onSelect = function(id) if not Form.painting and Form.draft then onSelect(Form.draft, id) Form:Touch() end end })
	return field(c, name, key, sel)
end

local function buildWhat(page)
	local c = card(page, "EVTF_WHAT")
	pick(c, "template", "RPTF_FROM_TEMPLATE", {}, function(d, id) FM.ApplyTemplate(d, id) end)   -- M32.10: a new event from a template
	edit(c, "title", "EVTF_TITLE", { maxLetters = GE().TITLE_MAX, write = function(d, v) d.title = v end })
	pick(c, "kind", "EVTF_TYPE", {}, function(d, id) FM.SetKind(d, id) end)
	pick(c, "category", "GRP_COL_ACTIVITY", FM.CategoryChoices(), function(d, id) FM.SetCategory(d, id) end)
	pick(c, "place", "RALLY_COL_WHERE", {}, function(d, id) FM.SetPlace(d, id) end)
	edit(c, "placeText", nil, { maxLetters = GE().WHERE_MAX, placeholder = L["EVTF_PLACE_TEXT"], write = function(d, v) d.where = v end })
	-- the pages of the handbook: a menu of checks that stays open
	c.pages = Widgets.Button(c, { icon = "menu_book", text = "", style = "outlined", dense = true, width = 200, onClick = function(b) Form:PagesMenu(b) end })
	field(c, "pages", "EVTF_PAGES", c.pages, 32)
	-- the description: a box of several lines that scrolls
	local area, scroll, box = ns.CopyBox.Area(c, 200)
	if Theme.fontObjects and Theme.fontObjects.Body then box:SetFontObject(Theme.fontObjects.Body) end
	box:SetMaxLetters(GE().TEXT_MAX)
	scroll:SetScript("OnSizeChanged", function(_, width) if width and width > 0 then box:SetWidth(width) end end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnTextChanged", function(self, user)
		if user and not Form.painting and Form.draft then Form.draft.text = self:GetText() or "" Form:Touch() end
	end)
	area:EnableMouse(true)
	area:SetScript("OnMouseDown", function() box:SetFocus() end)
	c.area, c.box = area, box
	c.count = text(c, "Small", "text-3")
	c.count:SetJustifyH("RIGHT")
	field(c, "description", "EVTF_DESC", area, 96)
	Widgets.Tooltip.Attach(area, { L["EVTF_DESC"], { text = L["EVTF_DESC_TIP"], token = "text-2" } }, "BOTTOM")
	return c
end

local function buildWhen(page)
	local c = card(page, "EVTF_WHEN")
	edit(c, "day", "EVTF_DAY", { maxLetters = 10, placeholder = L["EVTF_DAY_FORMAT"], write = function(d, v) d.day = v end })
	edit(c, "time", "EVTF_START", { maxLetters = 5, placeholder = L["EVTF_TIME_FORMAT"], write = function(d, v) d.time = v end })
	pick(c, "length", "EVTF_LASTS", FM.DurationChoices(), function(d, id) d.length = id end)
	pick(c, "closing", "EVTF_CLOSES", FM.ClosingChoices(), function(d, id) d.closing = id end)
	-- a repeat (M32.10): how often, how many days ahead its evenings show, its last day
	pick(c, "every", "RPTF_EVERY", FM.EveryChoices(), function(d, id) d.every = id end)
	pick(c, "ahead", "RPTF_AHEAD", {}, function(d, id) d.ahead = id end)
	edit(c, "last", "RPTF_LAST", { maxLetters = 10, placeholder = L["EVTF_DAY_FORMAT"], write = function(d, v) d.last = v end })
	c.hint = text(c, "Small", "text-3", true)
	return c
end

local function buildWho(page)
	local c = card(page, "EVTF_WHO")
	pick(c, "places", "GRPF_COL_SLOTS", FM.PlacesChoices(), function(d, id) FM.SetPlaces(d, id) end)
	edit(c, "level", "GRP_COL_LEVEL", { maxLetters = 2, write = function(d, v) FM.SetLevel(d, v) end })
	pick(c, "rank", "EVTF_WHO_CAN", {}, function(d, id) d.rank = id >= 0 and id or nil end)
	c.roles = {}
	for i, role in ipairs(FM.ROLE_ORDER) do
		local name = GE().ROLES[role]
		local fld = edit(c, "role" .. role, nil, { maxLetters = 2, write = function(d, v) FM.SetRole(d, role, v) end })
		fld.label = text(c, "Small", "text-2")
		fld.label:SetText(ns.Assets.RoleLabel(name, L["SEASON_FIELD_" .. name:upper()]))
		c.roles[i] = fld
	end
	c.roleHead = labelled(c, "EVTF_ROLES")
	c.full = Widgets.Segmented(c, { { id = "reserve", text = L["EVTF_RESERVE_LIST"] }, { id = "close", text = L["EVTF_CLOSE_FULL"] } }, function(id)
		if not Form.painting and Form.draft then Form.draft.full = id == "close" Form:Touch() end
	end)
	field(c, "full", "EVTF_WHEN_FULL", c.full, 32)
	Widgets.Tooltip.Attach(c.full, { L["EVTF_WHEN_FULL"], { text = L["EVTF_FULL_TIP"], token = "text-2" } }, "BOTTOM")
	c.see = labelled(c, "EVTF_PREVIEW")
	c.lines = {}
	for i = 1, 3 do c.lines[i] = text(c, i == 1 and "BodyMedium" or "Body", i == 1 and "text-1" or "text-2") end
	return c
end

local function build(page)
	local f = CreateFrame("Frame", nil, page)
	f:SetAllPoints(page)
	f.back = Widgets.Button(f, { icon = ns.Assets.ActionIcon("EVT_BACK"), text = L["EVT_BACK"], style = "text", dense = true, onClick = function() Form:Leave() end })
	f.back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.title = Widgets.Text(f, "H2", "text-1", "LEFT")
	f.title:SetWordWrap(false)
	f.title.tipsWhenCut = true
	f.body = ns.ScheduleCard.Scroller(f)
	f.what, f.when, f.who = buildWhat(f.body.page), buildWhen(f.body.page), buildWho(f.body.page)
	-- the foot
	f.bar = Widgets.Card(f, {})
	f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.bar:SetHeight(Form.FOOT)
	f.say = text(f.bar, "Small", "text-3", true)
	f.soon = Widgets.Button(f.bar, { icon = ns.Assets.ActionIcon("EVT_MAKE_GROUP"), text = L["EVT_MAKE_GROUP"], style = "tonal", dense = true, onClick = function() Form:Group() end })
	f.cancel = Widgets.Button(f.bar, { text = L["EVTF_CANCEL"], style = "outlined", dense = true, onClick = function() Form:Leave() end })
	f.publish = Widgets.Button(f.bar, { icon = ns.Assets.ActionIcon("EVTF_PUBLISH"), text = L["EVTF_PUBLISH"], style = "filled", dense = true, confirm = true,
		onClick = function() Form:Submit() end })
	f.publish:SetPoint("RIGHT", f.bar, "RIGHT", -Form.PAD, 0)
	f.cancel:SetPoint("RIGHT", f.publish, "LEFT", -8, 0)
	-- Tab goes through the boxes in the order of the page, Enter publishes
	local order = { f.what.fields.title.ctl, f.what.fields.placeText.ctl, f.what.box, f.when.fields.day.ctl, f.when.fields.time.ctl, f.when.fields.last.ctl, f.who.fields.level.ctl }
	for _, fld in ipairs(f.who.roles) do order[#order + 1] = fld.ctl end
	Widgets.FormKeys(order, f.publish)
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- The pages of the handbook
---------------------------------------------------------------------------------------------------------------------
function Form:PagesMenu(anchor)
	local d = self.draft
	if not d then return end
	local items = { { text = L["EVTF_PAGES_HEAD"], header = true } }
	local function chosen(slug) for _, one in ipairs(d.pages) do if one == slug then return true end end return false end
	local list = FM.PageChoices()
	if #list == 0 then items[#items + 1] = { text = L["EVTF_PAGES_NONE"], header = true } end
	for _, page in ipairs(list) do
		items[#items + 1] = { text = page.title, checked = chosen(page.slug), keepOpen = true, slug = page.slug, onClick = function()
			if FM.TogglePage(d, page.slug) then Form:Touch() end
		end }
	end
	Widgets.Menu.Show(anchor, items, 280)
end

local function pagesText(d)
	if #d.pages == 0 then return L["EVTF_PAGES_NONE"] end
	return L["EVTF_PAGES_N"]:format(#d.pages)
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
-- One row of fields in a card: the labels, the controls side by side by their weights, then the reasons under them. Returns the next y.
local function row(c, y, width, items, errors, opts)
	opts = opts or {}
	local live = {}
	for _, it in ipairs(items) do
		if it.fld.shown ~= false then live[#live + 1] = it
		else
			it.fld.ctl:Hide()
			if it.fld.label then it.fld.label:Hide() end
		end
	end
	local total, gap = 0, 12
	for _, it in ipairs(live) do total = total + (it.weight or 1) end
	local room, x, tall, labelled = width - gap * max(0, #live - 1), 0, 0, false
	for _, it in ipairs(live) do
		local fld, w = it.fld, floor(room * (it.weight or 1) / total)
		fld.ctl:Show()
		if fld.label then fld.label:Show() put(fld.label, c, Form.PAD + x, y, w) labelled = true end
		put(fld.ctl, c, Form.PAD + x, y + (fld.label and 16 or 0), w)
		x = x + w + gap
		tall = max(tall, fld.h)
	end
	if #live == 0 then return y end
	y = y + (labelled and 16 or 0) + tall + 4
	for _, name in ipairs(errors or {}) do
		local e = c.errs[name]
		if not e then e = text(c, "Small", "warn", true) c.errs[name] = e end
		local why = Form.problem and Form.problem.field == name and Form.problem.text
		e:SetShown(why and true or false)
		if why then
			Widgets.Say(e, why, "warn")
			put(e, c, Form.PAD, y, width)
			y = y + max(14, e:GetStringHeight() or 0) + 4
		end
	end
	return y + (opts.after or 8)
end

-- What each control shows: the draft's. Without a change of the text nothing is set again, so the cursor stays.
local function paint(f, d)
	local what, when, who = f.what, f.when, f.who
	local function set(c, name, value) local box = c.fields[name].ctl if box:GetText() ~= value then box:SetText(value) end end
	set(what, "title", d.title)
	set(what, "placeText", d.where)
	if what.box:GetText() ~= d.text then what.box:SetText(d.text) end
	set(when, "day", d.day)
	set(when, "time", d.time)
	set(when, "last", d.last or "")
	local templates = d.mode == "new" and d.kind == "o" and FM.TemplateChoices() or {}
	what.fields.template.shown = #templates > 0
	if #templates > 0 then
		what.fields.template.ctl:SetChoices(templates)
		what.fields.template.ctl:Select(d.template or "", true)
	end
	local plan = d.mode == "repeat"
	when.fields.every.shown, when.fields.ahead.shown, when.fields.last.shown = plan, plan, plan
	when.fields.day.shown = d.mode ~= "template"
	when.fields.day.label:SetText(L[plan and "RPTF_FIRST" or "EVTF_DAY"])
	if plan then
		when.fields.every.ctl:Select(d.every, true)
		when.fields.ahead.ctl:SetChoices(FM.AheadChoices(d.ahead))
		when.fields.ahead.ctl:Select(d.ahead, true)
		-- begun: the first day and how often stay (the names of the evenings depend on them)
		if when.fields.day.ctl.SetEnabled then when.fields.day.ctl:SetEnabled(not d.begun) end
		if when.fields.every.ctl.SetEnabled then when.fields.every.ctl:SetEnabled(not d.begun) end
	elseif when.fields.day.ctl.SetEnabled then when.fields.day.ctl:SetEnabled(true) end
	set(who, "level", d.level)
	for i, role in ipairs(FM.ROLE_ORDER) do if who.roles[i].ctl:GetText() ~= (d.roles[role] or "") then who.roles[i].ctl:SetText(d.roles[role] or "") end end
	local kinds = FM.KindChoices()
	local kind = what.fields.kind
	kind.ctl:SetChoices(kinds)
	kind.ctl:Select(d.kind, true)
	kind.shown = d.mode == "new" and #kinds > 1
	what.fields.category.ctl:SetChoices(FM.CategoryChoices())
	what.fields.category.ctl:Select(d.category, true)
	local list = FM.InstanceChoices(d.category, d.inst)
	local place = what.fields.place
	place.shown = list ~= nil
	if list then
		place.ctl:SetChoices(list)
		place.ctl:Select(d.useText and FM.TEXT or d.inst, true)
	end
	what.fields.placeText.shown = list == nil or d.useText == true
	what.pages:SetLabel(pagesText(d))
	local len = (d.text:gsub("[\128-\191]", "")):len()
	what.count:SetText(("%d/%d"):format(len, GE().TEXT_MAX))
	when.fields.length.ctl:SetChoices(FM.DurationChoices(d.length))
	when.fields.length.ctl:Select(d.length, true)
	when.fields.closing.ctl:SetChoices(FM.ClosingChoices(d.closing))
	when.fields.closing.ctl:Select(d.closing, true)
	who.fields.places.ctl:Select(d.places or 0, true)
	local ranks = { { id = -1, text = L["EVTF_EVERYBODY"] } }
	for _, r in ipairs(FM.RankChoices(0)) do ranks[#ranks + 1] = { id = r.id, text = L["EVT_FROM_RANK"]:format(r.text) } end
	who.fields.rank.ctl:SetChoices(ranks)
	who.fields.rank.ctl:Select(d.rank or -1, true)
	who.full:Select(d.full and "close" or "reserve")
end

local function drawWhat(c, d, width)
	local W = width - 2 * Form.PAD
	put(c.head, c, Form.PAD, 12)
	local y = 36
	local F = c.fields
	local first = { { fld = F.kind, weight = 1 }, { fld = F.category, weight = 1 } }
	y = row(c, y, W, { { fld = F.template } })
	y = row(c, y, W, { { fld = F.title } }, { "title" })
	y = row(c, y, W, first, { "category" })
	y = row(c, y, W, { { fld = F.place, weight = 1 }, { fld = F.placeText, weight = 1 } }, { "where" })
	y = row(c, y, W, { { fld = F.pages } }, { "pages" })
	F.pages.ctl:SetWidth(min(W, 260))
	-- the description
	F.description.label:Show()
	put(F.description.label, c, Form.PAD, y, W)
	put(F.description.ctl, c, Form.PAD, y + 16, W)
	F.description.ctl:SetHeight(96)
	put(c.count, c, Form.PAD, y + 16 + 98, W)
	c.count:SetWidth(W)
	y = y + 16 + 96 + 20
	local e = c.errs.description
	if not e then e = text(c, "Small", "warn", true) c.errs.description = e end
	local why = Form.problem and Form.problem.field == "description" and Form.problem.text
	e:SetShown(why and true or false)
	if why then Widgets.Say(e, why, "warn") put(e, c, Form.PAD, y, W) y = y + max(14, e:GetStringHeight() or 0) + 4 end
	c:SetHeight(y + 8)
	return y + 8
end

local function drawWhen(c, d, width)
	local W = width - 2 * Form.PAD
	put(c.head, c, Form.PAD, 12)
	local y, F = 36, c.fields
	y = row(c, y, W, { { fld = F.day }, { fld = F.time } }, { "start" })
	-- a start too near: the group finder is the answer (SPEC-30 §9.8)
	Form.soonShown = Form.problem ~= nil and Form.problem.field == "start" and Form.problem.soon == "soon"
	y = row(c, y, W, { { fld = F.length }, { fld = F.closing } }, { "duration", "closing" }, { after = 4 })
	y = row(c, y, W, { { fld = F.every }, { fld = F.ahead } }, { "every" })
	y = row(c, y, W, { { fld = F.last } }, { "last" }, { after = 4 })
	c.hint:SetText(Form.WhenHint(d))
	put(c.hint, c, Form.PAD, y, W)
	y = y + max(14, c.hint:GetStringHeight() or 0) + 12
	c:SetHeight(y)
	return y
end

local function drawWho(c, d, width)
	local W = width - 2 * Form.PAD
	put(c.head, c, Form.PAD, 12)
	local y, F = 36, c.fields
	if W >= 420 then
		y = row(c, y, W, { { fld = F.places, weight = 1.2 }, { fld = F.level, weight = 1 }, { fld = F.rank, weight = 1.6 } }, { "places", "level", "fromrank" })
	else
		y = row(c, y, W, { { fld = F.places }, { fld = F.level } }, { "places", "level" })
		y = row(c, y, W, { { fld = F.rank } }, { "fromrank" })
	end
	c.roleHead:Show()
	put(c.roleHead, c, Form.PAD, y, W)
	y = y + 18
	local items = {}
	for i, fld in ipairs(c.roles) do items[i] = { fld = fld } end
	y = row(c, y, W, items, { "roles" })
	F.full.label:Show()
	put(F.full.label, c, Form.PAD, y, W)
	put(F.full.ctl, c, Form.PAD, y + 16)
	y = y + 16 + 32 + 12
	return y
end

-- The line under the times: what they mean for this kind of form.
function Form.WhenHint(d)
	if d.mode == "template" then return L["RPTF_TEMPLATE_HINT"] end
	if d.mode == "repeat" then
		local b = FM.ParseStart(d.day, "00:00")
		local h = FM.Minutes(d.time)
		local first = b and h and FM.RepeatText(math.floor(b / 86400), h, d.every) or L["RPTF_FIRST"]
		return L[d.begun and "RPTF_HINT_BEGUN" or "RPTF_HINT"]:format(first, GE().REPEAT_DAYS / 7)
	end
	if d.evening then return L["EVTF_ONE_HINT"]:format(GE().MOVE) end
	return d.mode == "edit" and L["EVTF_MOVE_HINT"]:format(GE().MOVE) or L["EVTF_START_HINT"]:format(GE().SOONEST / 60, GE().AHEAD)
end

-- The three cards in their places and the scroll page as high as they are.
function Form:Layout(f, d, width)
	local wide = width >= Form.TWO
	local inner = f.body.scroll:GetWidth()
	if not inner or inner < 100 then inner = width - 2 * Form.PAD end
	f.body.page:SetWidth(inner)
	local colW = wide and floor((inner - Form.GAP) / 2) or inner
	local hWhat, hWhen = drawWhat(f.what, d, colW), drawWhen(f.when, d, colW)
	local hWho = drawWho(f.who, d, colW)
	local who = f.who
	-- what the members see, under the last row
	who.see:Show()
	put(who.see, who, Form.PAD, hWho + 4, colW - 2 * Form.PAD)
	local lines = FM.Preview(d)
	local y = hWho + 24
	for i, fs in ipairs(who.lines) do
		fs:SetText(escape(lines[i] or ""))
		put(fs, who, Form.PAD, y, colW - 2 * Form.PAD)
		y = y + 20
	end
	hWho = y + 8
	who:SetHeight(hWho)
	f.what:SetWidth(colW) f.when:SetWidth(colW) f.who:SetWidth(colW)
	put(f.what, f.body.page, 0, 0)
	put(f.when, f.body.page, 0, hWhat + Form.GAP)
	if wide then
		put(f.who, f.body.page, colW + Form.GAP, 0)
		f.body:Fit(max(hWhat + Form.GAP + hWhen, hWho))
	else
		put(f.who, f.body.page, 0, hWhat + Form.GAP + hWhen + Form.GAP)
		f.body:Fit(hWhat + hWhen + hWho + 2 * Form.GAP)
	end
end

function Form:Draw(page)
	local d = self.draft
	if not d then return false end
	self.frame = self.frame or build(page)
	local f = self.frame
	if f:GetParent() ~= page then   -- the page of templates and repeats draws the same form (M32.10)
		f:SetParent(page)
		f:ClearAllPoints()
		f:SetAllPoints(page)
	end
	f:Show()
	local width = page:GetWidth() or 0
	if width < 100 then width = 900 end
	self.problem = Form.Problem()
	self.painting = true
	for _, c in ipairs({ f.what, f.when, f.who }) do for _, fld in pairs(c.fields) do fld.shown = nil end end
	paint(f, d)
	self.painting = nil
	f.title:SetText(L[Form.TITLES[d.mode] and Form.TITLES[d.mode][d.id and 2 or 1] or d.mode == "edit" and (d.evening and "EVTF_EDIT_ONE" or "EVTF_EDIT")
		or d.mode == "duplicate" and "EVTF_DUP" or d.kind == "o" and "EVTF_NEW_O" or "EVTF_NEW_M"])
	f.title:ClearAllPoints()
	f.title:SetPoint("LEFT", f.back, "RIGHT", 12, 0)
	f.title:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.body:ClearAllPoints()
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Form.HEAD)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, Form.FOOT + Form.GAP)
	self:Layout(f, d, width)
	-- the foot: the first thing that is wrong that no field owns, else a hint
	local p, say, token = self.problem, nil, "text-3"
	if p and not p.field then say, token = p.text, "warn"
	elseif self.said then say, token = self.said.text, self.said.token
	elseif d.discord then say = L["EVTD_HINT"]:format(d.discord.n)   -- M32.11
	else say = L[FM.IsPlan(d) and (d.mode == "template" and "RPTF_HINT_TEMPLATE" or "RPTF_HINT_REPEAT") or d.mode == "edit" and "EVTF_HINT_EDIT" or "EVTF_HINT_NEW"] end
	Widgets.Say(f.say, say, token)
	f.soon:SetShown(self.soonShown == true)
	f.soon:ClearAllPoints()
	f.cancel:ClearAllPoints()
	f.publish:ClearAllPoints()
	f.publish:SetPoint("RIGHT", f.bar, "RIGHT", -Form.PAD, 0)
	f.cancel:SetPoint("RIGHT", f.publish, "LEFT", -8, 0)
	f.publish:SetLabel(L[(d.mode == "edit" or FM.IsPlan(d)) and "EVT_SAVE" or "EVTF_PUBLISH"])
	local left = Form.PAD
	f.say:ClearAllPoints()
	f.say:SetPoint("LEFT", f.bar, "LEFT", left, 0)
	f.say:SetPoint("RIGHT", f.cancel, "LEFT", -12 - (self.soonShown and (f.soon:GetWidth() or 120) + 8 or 0), 0)
	f.soon:SetPoint("RIGHT", f.cancel, "LEFT", -12, 0)
	return true
end

if ns.addon then ns.addon.ScheduleForm = Form end
