-- ProfileEditor: the "Public profile" page of the Officers destination (M20.3; SPEC-25 §3, §4, §9.2, §11; SPEC-10
-- Q141-Q162). Lua 5.1. Adapted from Azeroth Guild Finder (UI/Editor.lua and UI/EditorSteps.lua), same owner, GPL-3.0
-- (ADR 0018), rebuilt with Accord's widgets and theme (ui-style §9): a side menu of the seven pages (the count of what is
-- still missing on each), the form of the page in a card, and at its right the LIVE PREVIEW of what a player outside the
-- guild will see. In a narrow page the preview takes the form's place with the Preview button.
--
-- The preview is drawn from ProfileEditorModel.Answer, which is GuildProfile.Answer of the record Publish would write:
-- the same closed list of fields an outsider's answer is built from, so the two match field by field (the test of M20.3).
-- The draft stays on this computer (AzerothAccordCharDB.gprofileDraft[guild key], Q161) and is never sent: only Publish
-- and Save changes write the record (GuildProfile:Commit, one revision with the parts switched on); Take back is the
-- one other write. Only with the switch `discovery`, and only for the officers (Q141); the demo mode shows an invented
-- profile and writes nothing (SPEC-25 §13). With the switch `catalog`, the Publish page also has *List in the realm
-- catalogue* (M24.6, SPEC-25 §16.2): not part of the draft, it writes `gcat` at once, only with the profile published.
--
--   Editor:Open([step])       the Officers destination on this page (and on a page of the form)
--   Editor:Load()             the draft, else the record held, else a new profile (the tabard's emblem when there is one)
--   Editor:Set(patch)         a change of the draft: kept, preview and checklist redrawn
--   Editor:GoStep(id)         another page of the form
--   Editor:Commit()           Publish / Save changes; returns the record, or nil and why
--   Editor:TakeBack()         the first click asks, the second takes the profile back (it stays for the next Publish)
--   Editor:Discard()          the draft is dropped, the record held comes back
--   Editor:SetCatalog(on)     *List in the realm catalogue*; returns the record, or nil and why
--   Editor.PreviewLines(card, ctx)  the lines the preview shows (plain, tested offline)
local ADDON_NAME, ns = ...
ns = ns or {}
local Editor = {}
ns.ProfileEditor, ns.modules = Editor, ns.modules or {}
ns.modules.ProfileEditor = Editor

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, tonumber = type, ipairs, pairs, tostring, tonumber
local floor, max, min = math.floor, math.max, math.min

Editor.PAGE_ID = "profile"
Editor.PREVIEW_WIDTH = 300      -- the preview column at the right of the form
Editor.PREVIEW_BANNER = 64     -- the banner strip at the top of the preview (M20.7)
Editor.WIDE = 700               -- a card at least this wide shows the form and the preview side by side
Editor.NARROW_MENU = 700        -- a page narrower than this has the steps in a field of the card's first row, not in a menu at its left (#755)
Editor.FOOTER = 52
Editor.PAD = 16
Editor.GAP = 14                 -- between two blocks of the form
Editor.LABEL = 20               -- the line of a block's name
Editor.WHEEL = 40
Editor.DESC_HEIGHT = 150

Editor.step = "identity"
Editor.showPreview = false

local function M() return ns.ProfileEditorModel end
local function GP() return ns.GuildProfile end
local function E() return ns.ProfileEnums end
local function GC() return ns.GuildCatalog end
local function now() return ns.Compat.ServerTime() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

local function text(parent, font, token, lines)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap((lines or 1) > 1)
	if fs.SetMaxLines then fs:SetMaxLines(lines or 1) end
	if fs.SetJustifyV then fs:SetJustifyV("TOP") end
	return fs
end

local function say(fs, line, token) Widgets.Say(fs, line or "", token or "text-2") end

-- Who may see the page: the officers, with the switch on (the demo too, read only).
function Editor.Visible()
	return GP() ~= nil and GP().Enabled() and ((ns.Role ~= nil and ns.Role:IsOfficer()) or demo())
end

---------------------------------------------------------------------------------------------------------------------
-- The draft (AzerothAccordCharDB.gprofileDraft[guild key] = { f = fields, base = rev, at = time }, Q161)
---------------------------------------------------------------------------------------------------------------------
local function guildKey() return ns.GuildKey and ns.GuildKey:Current() or nil end

function Editor.Draft()
	local key = guildKey()
	local all = key and ns.Config and ns.Config:Get("char.gprofileDraft")
	local d = type(all) == "table" and all[key] or nil
	if type(d) ~= "table" or type(d.f) ~= "table" then return nil end
	return d
end

local function writeDraft(entry)
	local key = guildKey()
	if not (key and ns.Config) then return false end
	local all = {}
	for k, v in pairs(ns.Config:Get("char.gprofileDraft") or {}) do all[k] = v end
	all[key] = entry
	return ns.Config:Set("char.gprofileDraft", all)
end

function Editor.ClearDraft() return writeDraft(nil) end

---------------------------------------------------------------------------------------------------------------------
-- The state
---------------------------------------------------------------------------------------------------------------------
-- The record held now (nil: none, or the switch off).
local function held() return GP():Get() end

function Editor:Load()
	self.confirmArm = nil
	self.conflict, self.armed = nil, nil
	if demo() then
		self.fields, self.base, self.readOnly = M().DemoFields(), nil, true
		return self.fields
	end
	self.readOnly = false
	local rec = held()
	local d = Editor.Draft()
	if d then
		self.fields, self.base = M().Strip(d.f), d.base
		self.draftAt = d.at
	elseif rec then
		self.fields, self.base, self.draftAt = M().FromRecord(rec), rec.rev, nil
	else
		-- a new profile: the default parts (Q142) and the guild tabard's emblem when the game gives one
		local fields = { pub = GP().DEFAULT_PUB }
		local emb = ns.Emblem and ns.Emblem.ReadTabard()
		if emb then fields.emb = emb end
		self.fields, self.base, self.draftAt = fields, nil, nil
	end
	return self.fields
end

-- true when the draft would save something else than the record held.
function Editor:Changed()
	local rec = held()
	if not rec then return true end
	return not M().Same(self.fields or {}, M().FromRecord(rec))
end

function Editor:Fields()
	if not self.fields then self:Load() end
	return self.fields
end

-- A change of the draft (a patch of fields; `false` clears one): kept on this computer unless it equals the record.
function Editor:Set(patch)
	if self.readOnly then return false end
	self.fields = M().Patch(self:Fields(), patch)
	self.armed = nil
	if self:Changed() then
		self.draftAt = floor(now())
		writeDraft({ f = M().Strip(self.fields), base = self.base, at = self.draftAt })
	else
		self.draftAt = nil
		Editor.ClearDraft()
	end
	self:Redraw()
	return true
end

-- The context of the main button.
function Editor:Context()
	local rec = held()
	local ok, why = GP():CanWrite(), nil
	if not ok then why = demo() and "demo" or (GP().Enabled() and "authority" or "off") end
	return { canWrite = ok and not self.readOnly, why = why, published = rec ~= nil and rec.on == true,
		changed = self:Changed(), conflict = self.conflict }
end

function Editor:Answer()
	local fields = self:Fields()
	local stats
	if M().PartOn(fields, "members") then
		stats = demo() and M().DEMO_STATS or (ns.GuildStats and ns.GuildStats:Current())
	end
	local extra = {}
	if M().PartOn(fields, "raids") then
		extra.rp = demo() and M().DEMO_RAIDS or (ns.RaidProgress and ns.RaidProgress:Current())
	end
	if M().PartOn(fields, "numbers") then
		extra.gs = demo() and M().DEMO_NUMBERS or (ns.GuildActivity and ns.GuildActivity:Current())
	end
	return M().Answer(fields, held(), stats, now(), extra), stats
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function nameOf(guid)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or L["GPED_ANOTHER_OFFICER"]
end

function Editor:Commit()
	local view = M().View(self:Fields())
	local ctx = self:Context()
	local action = M().Action(view, ctx)
	if not action.enabled then
		self.status = { text = action.reason, token = "err" }
		if action.step then self.step = action.step end
		self:Redraw()
		return nil, action.kind
	end
	local rec0 = held()
	local base = self.base
	if self.conflict and rec0 then base = rec0.rev end   -- the officer chose to write over the other version
	local clean = M().Clean(self.fields)
	local rec, why, extra = GP():Commit(self.fields, base, { pub = clean.pub, on = true })
	if not rec then
		if why == "changed" then
			self.conflict = nameOf(extra)
			self.status = { text = M().Explain("changed", self.conflict), token = "warn" }
		elseif why == "incomplete" then
			self.status = { text = M().Explain(why), token = "err" }
		else
			self.status = { text = M().Explain(why), token = "err" }
		end
		self:Redraw()
		return nil, why
	end
	self.conflict, self.armed = nil, nil
	self.base = rec.rev
	self.fields = M().FromRecord(rec)
	self.draftAt = nil
	Editor.ClearDraft()
	self.status = { text = L[action.mode == "save" and "GPED_SAVED" or "GPED_PUBLISHED"], token = "ok" }
	self:Redraw()
	return rec
end

-- Take back: the first click asks (the button says Confirm), the second takes the profile back.
function Editor:TakeBack()
	local rec = held()
	if not (rec and rec.on) then return nil, "missing" end
	if not self.armed then
		self.armed = true
		self.status = { text = L["GPED_TAKE_BACK_ASK"], token = "warn" }
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local out, why = GP():Publish(false)
	if not out then
		self.status = { text = M().Explain(why), token = "err" }
	else
		self.base = out.rev
		self.status = { text = L["GPED_TAKEN_BACK"], token = "ok" }
	end
	self:Redraw()
	return out, why
end

-- The officers' choice of the realm catalogue, written at once (SPEC-25 §16.2). A refusal leaves the switch as the
-- record says (the redraw) and says why.
function Editor:SetCatalog(on)
	if self.readOnly or not GC() then return nil, "off" end
	local rec, why = GC():Set(on and true or false)
	if rec then
		self.status = { text = L[rec.on and "GPED_CATALOG_ON" or "GPED_CATALOG_OFF"], token = "ok" }
	else
		self.status = { text = why == "rate" and L["GPED_CATALOG_RATE"] or M().Explain(why), token = "err" }
	end
	self:Redraw()
	return rec, why
end

-- "Discard changes" drops the draft for good: "press, then Confirm".
function Editor:PressDiscard()
	if not Widgets.Confirmed(self, "discard") then
		self:Redraw()
		return "armed"
	end
	self:Discard()
	return true
end

function Editor:Discard()
	Editor.ClearDraft()
	self.fields = nil
	self:Load()
	self.status = { text = L["GPED_DISCARDED"], token = "text-2" }
	self:Redraw()
end

-- Opens the Officers destination on this page (and on a page of the form).
function Editor:Open(step)
	if step and M().StepIndex(step) then self.step = step end
	if not (ns.OfficersView and Editor.Visible()) then return false end
	return ns.OfficersView:OpenPage(Editor.PAGE_ID)
end

function Editor:GoStep(id)
	if not M().StepIndex(id) then return false end
	self.step = id
	self.showPreview = false
	self:Redraw()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The preview: lines from a card (ProfileEditorModel.Card of an answer); plain, so the tests read them
---------------------------------------------------------------------------------------------------------------------
-- ctx: published (the record held is on), statsNote (the Members part is on but nothing would be shown), now.
-- Each line: { id, font, token, text, gap (points above it), tip }.
function Editor.PreviewLines(card, ctx)
	ctx = ctx or {}
	local out = {}
	local function add(id, font, token, line, gap, tip)
		if line and line ~= "" then out[#out + 1] = { id = id, font = font, token = token, text = line, gap = gap or 4, tip = tip } end
	end
	if not card then return out end
	add("name", "H1", "text-1", card.name ~= "" and card.name or L["GPED_GUILD_NAME_UNKNOWN"], 8)
	add("sub", "Body", "text-2", card.sub)
	local meta = {}
	if card.faction then meta[#meta + 1] = card.faction == "Horde" and L["GPED_FACTION_HORDE"] or L["GPED_FACTION_ALLIANCE"] end
	if card.langs then meta[#meta + 1] = card.langs end
	if card.pace then meta[#meta + 1] = card.pace end
	add("meta", "Small", "text-2", table.concat(meta, " · "), 6, card.langNames and { card.langNames, card.paceTip } or nil)
	local dates = {}
	if card.listed then dates[#dates + 1] = L["GPED_LISTED_SINCE"]:format(M().DayText(card.listed)) end
	if card.updated then dates[#dates + 1] = L["GPED_UPDATED"]:format(M().AgeText((ctx.now or card.updated) - card.updated)) end
	add("dates", "Small", "text-3", table.concat(dates, " · "))
	if card.looking then
		local lk = card.looking
		add("looking", "H2", "text-1", L["GPED_SEC_LOOKING"], 14)
		add("lookingStatus", "Body", lk.badge and lk.badge.tone or "text-2", lk.status)
		for _, c in ipairs(lk.classes) do
			local parts = {}
			if c.specs and #c.specs > 0 then
				for _, sp in ipairs(c.specs) do parts[#parts + 1] = sp.name end
			else
				for _, r in ipairs(c.roles) do parts[#parts + 1] = r.text end
			end
			add("class" .. c.id, "Body", "text-1", c.name .. ": " .. table.concat(parts, ", "))
		end
		if lk.newb then add("newb", "Small", "text-2", L["GPED_NEWB_YES"]) end
	end
	if card.about then
		add("about", "H2", "text-1", L["GPROF_PART_ABOUT"], 14)
		add("desc", "Body", "text-1", card.about.desc)
	end
	if card.activity then
		local a = card.activity
		add("activity", "H2", "text-1", L["GPROF_PART_ACTIVITY"], 14)
		local tags = {}
		for i, t in ipairs(a.tags) do tags[i] = t end   -- the order says the importance, no numbers (#397)
		add("tags", "Body", "text-1", table.concat(tags, " · "))
		local when = {}
		if a.days then when[#when + 1] = a.days end
		if a.time then when[#when + 1] = a.time end
		add("when", "Body", "text-1", table.concat(when, " · "))
		add("utc", "Small", "text-3", a.utc)
	end
	if card.requirements then
		local r = card.requirements
		add("requirements", "H2", "text-1", L["GPROF_PART_REQUIREMENTS"], 14)
		if r.level then add("minL", "Body", "text-1", L["GPED_REQ_LEVEL"]:format(r.level)) end
		if r.itemLevel then add("minI", "Body", "text-1", L["GPED_REQ_ILVL"]:format(r.itemLevel)) end
		add("note", "Body", "text-2", r.note)
	end
	if card.members then
		local m = card.members
		add("members", "H2", "text-1", L["GPROF_PART_MEMBERS"], 14)
		add("active", "Body", "text-1", L["GPED_MEM_ACTIVE"]:format(m.active or 0, m.total or 0))
		if m.uniqueLo then
			local range = m.uniqueLo == m.uniqueHi and tostring(m.uniqueLo) or (m.uniqueLo .. "–" .. tostring(m.uniqueHi))
			add("unique", "Body", "text-1", L["GPED_MEM_UNIQUE"]:format(range), nil, { L["GPED_MEM_UNIQUE_TIP"] })
		end
		if m.max then add("max", "Body", "text-1", L["GPED_MEM_MAX"]:format(m.max)) end
		local cls = {}
		for _, c in ipairs(m.classes) do cls[#cls + 1] = c.name .. " " .. c.n end
		add("classes", "Small", "text-2", table.concat(cls, " · "))
	elseif ctx.statsNote then
		add("members", "H2", "text-1", L["GPROF_PART_MEMBERS"], 14)
		add("noStats", "Small", "text-3", L["GPED_MEM_NOT_ENOUGH"])
	end
	if card.raids then
		add("raids", "H2", "text-1", L["GPROF_PART_RAIDS"], 14)
		for _, r in ipairs(card.raids.rows) do
			if r.killed > 0 then
				add("raid" .. r.map, "Body", r.done and "ok" or "text-1", L["GPAGE_RAID_ROW"]:format(r.name, r.killed, r.total))
			end
		end
		add("raidSource", "Small", "text-3", L["GPAGE_RAID_SOURCE"])
	end
	if card.numbers then
		local n = card.numbers
		add("numbers", "H2", "text-1", L["GPROF_PART_NUMBERS"], 14)
		local parts = {}
		for i, key in ipairs(ns.GuildActivity and ns.GuildActivity.KEYS or {}) do
			parts[#parts + 1] = L["GPAGE_NUM_" .. key:upper()] .. " " .. tostring(n.week[i] or 0)
		end
		add("numbersWeek", "Body", "text-1", table.concat(parts, " · "))
		add("numbersSource", "Small", "text-3", L["GPAGE_NUM_SOURCE"]:format(n.sources or 0,
			M().WholeDayText(ns.RaidProgress and ns.RaidProgress.TimeOf(n.since or 0) or nil)))
	end
	if card.contact then
		add("contact", "H2", "text-1", L["GPROF_PART_CONTACT"], 14)
		add("discord", "Mono", "text-1", card.contact.link)
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Frames: small builders
---------------------------------------------------------------------------------------------------------------------
-- A block of the form: its name, an optional hint under it; returns the y where the control goes.
local function label(page, key, y, hintKey)
	local t = text(page, "H2", "text-1")
	t:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
	t:SetText(L[key])
	y = y + Editor.LABEL
	if hintKey then
		local h = text(page, "Small", "text-2", 3)
		h:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
		h:SetPoint("RIGHT", page, "RIGHT", 0, 0)
		h:SetText(L[hintKey])
		page.hints = page.hints or {}
		page.hints[#page.hints + 1] = h
		y = y + 30
	end
	return y, t
end

-- A multi-line box (the description): the field, its scroll frame and edit box.
local function area(parent, onText)
	local field = Widgets.TextArea(parent)
	local scroll = CreateFrame("ScrollFrame", nil, field)
	scroll:SetPoint("TOPLEFT", field, "TOPLEFT", 10, -8)
	scroll:SetPoint("BOTTOMRIGHT", field, "BOTTOMRIGHT", -10, 8)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * Editor.WHEEL)))
	end)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(0)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetWidth(300)
	scroll:SetScrollChild(edit)
	scroll:SetScript("OnSizeChanged", function(_, width) if width and width > 0 then edit:SetWidth(width) end end)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function(self, user) if user then onText(self:GetText()) end end)
	field:EnableMouse(true)
	field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	field:Track(edit)
	field.scroll, field.edit = scroll, edit
	function field:SetText(v) if self.edit:GetText() ~= v then self.edit:SetText(v or "") end end
	return field
end

-- A menu shows `id`, or its placeholder for nil (Widgets.Select has no "nothing chosen" call: its list is set again).
local function choose(sel, id)
	if id ~= nil and sel:Select(id, true) then return end
	if sel.value ~= nil then
		sel.value = nil
		sel:SetChoices(sel.choices)
	end
end

local function setBox(box, value)
	value = value or ""
	if box:GetText() ~= value then box:SetText(value) end
end

-- A row of chips that wraps; items = { { id, text, tip } }. onClick(id).
local function chipRow(page, onClick)
	local row = CreateFrame("Frame", nil, page)
	row.chips = {}
	function row:SetItems(items)
		for i, item in ipairs(items) do
			local c = self.chips[i]
			if not c then
				c = Widgets.Chip(self, { text = "", onClick = function(chip) onClick(chip.id) end })
				Widgets.Tooltip.Attach(c, function(chip) return chip.tip end)
				self.chips[i] = c
			end
			c.id, c.tip = item.id, item.tip
			c:SetLabel(item.text)
			c:SetSelected(item.on == true)
			c:SetEnabled(item.enabled ~= false)
			c:Show()
		end
		for i = #items + 1, #self.chips do self.chips[i]:Hide() end
		self.count = #items
	end
	function row:Place(width)
		local shown = {}
		for i = 1, self.count or 0 do shown[i] = self.chips[i] end
		local h = Widgets.Flow(self, shown, width, 32, 8, 0, 0)
		self:SetSize(width, max(h, 1))
		return h
	end
	return row
end

---------------------------------------------------------------------------------------------------------------------
-- The pages of the form. Each page has Build(page) and Fill(page, fields) -> the height it takes.
---------------------------------------------------------------------------------------------------------------------
local Pages = {}
Editor.Pages = Pages

-- Identity -----------------------------------------------------------------------------------------------------------
Pages.identity = {}
function Pages.identity.Build(p)
	local y = label(p, "GPED_GUILD_NAME", 0, "GPED_GUILD_NAME_HINT")
	p.name = text(p, "BodyLarge", "text-1")
	p.name:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	y = y + 24 + Editor.GAP
	y = label(p, "GPED_SUB", y, "GPED_SUB_HINT")
	p.sub = Widgets.EditBox(p, { dense = true, maxLetters = 240, placeholder = L["GPED_SUB_PLACEHOLDER"],
		onChange = function(value, user)
			if not user then return end
			local cut = M().Clamp(value, M().SubMax())
			Editor:Set({ sub = cut ~= "" and cut or false })
		end, onEnter = function() p.sub:ClearFocus() end })
	p.sub:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.sub:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.subCount = text(p, "Small", "text-3")
	p.subCount:SetPoint("TOPRIGHT", p.sub, "BOTTOMRIGHT", 0, -4)
	y = y + 36 + 20 + Editor.GAP
	y = label(p, "GPED_EMBLEM", y, "GPED_EMBLEM_HINT")
	p.emblem = ns.Emblem.Create(p, 96)
	p.emblem:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.mode = Widgets.Segmented(p, { { id = "tabard", text = L["GPED_EMB_TABARD"] }, { id = "custom", text = L["GPED_EMB_CUSTOM"] } },
		function(id) if not p.filling then Pages.identity.OnMode(p, id) end end)
	p.mode:SetPoint("TOPLEFT", p.emblem, "TOPRIGHT", 16, 0)
	p.design = Widgets.Button(p, { text = L["GPED_EMB_DESIGN"], icon = "palette", style = "tonal", dense = true,
		onClick = function() Pages.identity.OpenDesigner(p) end })
	p.design:SetPoint("TOPLEFT", p.mode, "BOTTOMLEFT", 0, -10)
	p.embState = text(p, "Small", "text-2", 3)
	p.embState:SetPoint("TOPLEFT", p.design, "BOTTOMLEFT", 0, -8)
	p.embState:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	y = y + 96 + Editor.GAP
	-- the custom logo (#401, SPEC-25 §3.8): a code made with the web converter of the project's site (the wiki says
	-- where; no link in the addon), pasted here and saved apart from the draft, in its own record (Data/GuildLogo.lua)
	y = label(p, "GPED_LOGO", y, "GPED_LOGO_HINT")
	p.logoPreview = ns.Emblem.Create(p, Editor.LOGO_PREVIEW)
	p.logoPreview:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.logoBox = area(p, function(value) Pages.identity.OnLogoText(p, value) end)
	p.logoBox:SetPoint("TOPLEFT", p.logoPreview, "TOPRIGHT", 16, 0)
	p.logoBox:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.logoBox:SetHeight(Editor.LOGO_PREVIEW)
	Widgets.Tooltip.Attach(p.logoBox.edit, { L["GPED_LOGO"], L["GPED_LOGO_PASTE_TIP"] })
	y = y + Editor.LOGO_PREVIEW + 10
	p.logoSave = Widgets.Button(p, { text = L["GPED_LOGO_SAVE"], icon = ns.Assets.ActionIcon("GPED_LOGO_SAVE"),
		style = "tonal", dense = true, onClick = function() Pages.identity.SaveLogo(p) end })
	p.logoSave:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.logoRemove = Widgets.Button(p, { confirm = true, text = L["GPED_LOGO_REMOVE"], icon = ns.Assets.ActionIcon("GPED_LOGO_REMOVE"),
		style = "text", dense = true, onClick = function() Pages.identity.RemoveLogo(p) end })
	p.logoRemove:SetPoint("LEFT", p.logoSave, "RIGHT", 8, 0)
	Widgets.Tooltip.Attach(p.logoRemove, { L["GPED_LOGO_REMOVE"], L["GPED_LOGO_REMOVE_TIP"] })
	y = y + 36
	p.logoState = text(p, "Small", "text-2", 3)
	p.logoState:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.logoState:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	y = y + 34
	p.logoHow = text(p, "Small", "text-3", 3)
	p.logoHow:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.logoHow:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.logoHow:SetText(L["GPED_LOGO_HOW"])
	y = y + 30 + Editor.GAP
	-- the banner of the guild page (M20.7): Guild Finder's gallery, the Default tile first
	y = label(p, "GPED_BANNER", y, "GPED_BANNER_HINT")
	p.tiles = {}
	local list = { false }
	for _, e in ipairs(ns.Banners.List()) do list[#list + 1] = e end
	for n, e in ipairs(list) do
		local tile = Pages.identity.Tile(p, e or nil)
		tile:SetPoint("TOPLEFT", p, "TOPLEFT", ((n - 1) % Editor.TILES_PER_ROW) * (Editor.TILE_W + 8),
			-(y + floor((n - 1) / Editor.TILES_PER_ROW) * (Editor.TILE_H + 8)))
		p.tiles[#p.tiles + 1] = tile
	end
	local rows = math.ceil(#list / Editor.TILES_PER_ROW)
	p.boxes = { p.sub }
	Widgets.FormKeys({ p.sub, p.logoBox })
	p.bottom = y + rows * (Editor.TILE_H + 8)
end

Editor.TILE_W, Editor.TILE_H, Editor.TILES_PER_ROW = 96, 32, 3
Editor.LOGO_PREVIEW = 64

-- The custom logo (#401) ---------------------------------------------------------------------------------------------
local function GL() return ns.GuildLogo end

-- Whether this officer may save or remove the logo here (not in the demo, with the authority of the profile).
function Pages.identity.CanLogo()
	return not Editor.readOnly and GL() ~= nil and GL():CanWrite()
end

-- The text typed or pasted in the box (kept until it is saved; not part of the draft).
function Pages.identity.OnLogoText(p, value)
	Editor.logoText = value
	Editor.logoArmed, Editor.logoSaid = nil, nil
	Pages.identity.FillLogo(p)
end

-- Saves the pasted code: true, or false and why (the message is in the state line).
function Pages.identity.SaveLogo(p)
	if not Pages.identity.CanLogo() then return false, "authority" end
	local rec, why, bad = GL():Save(Editor.logoText)
	if rec then
		Editor.logoText, Editor.logoArmed, Editor.logoSaid = nil, nil, { "GPED_LOGO_SAVED", "ok" }
		p.logoBox:SetText("")
	elseif why == "invalid" then
		Editor.logoSaid = { GL().Reason(bad), "err" }
	else
		Editor.logoSaid = { why == "rate" and "GPED_LOGO_RATE" or "GPED_LOGO_FAILED", "err" }
	end
	Pages.identity.FillLogo(p)
	return rec ~= nil, why
end

-- Removes the guild's logo, at the second click (the code is gone: the converter makes it again).
function Pages.identity.RemoveLogo(p)
	if not Pages.identity.CanLogo() then return false, "authority" end
	if not Editor.logoArmed then
		Editor.logoArmed = true
		Pages.identity.FillLogo(p)
		return false, "armed"
	end
	local rec, why = GL():Remove()
	Editor.logoArmed = nil
	Editor.logoSaid = rec and { "GPED_LOGO_REMOVED", "ok" } or { "GPED_LOGO_FAILED", "err" }
	Pages.identity.FillLogo(p)
	return rec ~= nil, why
end

-- The state of the logo block: { line, token, preview = code | nil, save = enabled, remove = enabled }.
function Pages.identity.LogoState()
	local Logo = GL()
	if not Logo then return { line = "", token = "text-2" } end
	local saved = Logo:Get()
	local typed = Editor.logoText
	local can = Pages.identity.CanLogo()
	local out = { token = "text-2", preview = saved }
	if typed and typed:match("%S") then
		local logo, why = Logo.Decode(typed)
		if logo then
			out.preview = logo.code
			out.save = can and logo.code ~= saved
			out.line = (logo.code == saved and L["GPED_LOGO_SAME"] or L["GPED_LOGO_VALID"]):format(logo.w, logo.h, logo.n)
			out.token = "ok"
		else
			out.line, out.token = L[Logo.Reason(why)], "err"
		end
	elseif Editor.logoSaid then
		out.line, out.token = L[Editor.logoSaid[1]], Editor.logoSaid[2]
	elseif saved then
		local logo = Logo.Decode(saved)
		out.line = logo and L["GPED_LOGO_SET"]:format(logo.w, logo.h, logo.n) or L["GPED_LOGO_NONE"]
	else
		out.line = L["GPED_LOGO_NONE"]
	end
	if out.preview and not Logo.Shown() then out.line = ns.Locales.Sentences(out.line, L["GPED_LOGO_HIDDEN"]) end
	out.remove = can and saved ~= nil
	return out
end

function Pages.identity.FillLogo(p)
	local st = Pages.identity.LogoState()
	p.logoPreview:SetEmblem(ns.Emblems.Sanitize(Editor:Fields().emb), ns.Compat.Guild.GuildName(), st.preview)
	say(p.logoState, st.line, st.token)
	p.logoSave:SetEnabled(st.save == true)
	p.logoRemove:SetEnabled(st.remove == true)
	p.logoRemove:SetLabel(Editor.logoArmed and L["GPED_LOGO_REMOVE_CONFIRM"] or L["GPED_LOGO_REMOVE"])
	p.logoBox.edit:EnableKeyboard(Pages.identity.CanLogo())
	if not Editor.logoText then p.logoBox:SetText("") end
	return st
end

-- A tile of the banner gallery (Guild Finder's EditorSteps buildTile): the picture cropped to the tile, or "Default";
-- the chosen one has the accent ring. A click writes `bg` (Default clears it).
function Pages.identity.Tile(p, entry)
	local b = CreateFrame("Button", nil, p)
	b:SetSize(Editor.TILE_W, Editor.TILE_H)
	b.index = entry and entry.index or nil
	b.fill = Theme.Slice(b, "rr_fill_8", "surface-3", "BACKGROUND")
	b.fill:SetAllPoints(b)
	if entry then
		b.art = b:CreateTexture(nil, "ARTWORK")
		b.art:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
		b.art:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
		b.art:SetTexture(ns.Assets.Banner(entry.texture))
		b.art:SetTexCoord(1 - (Editor.TILE_W / Editor.TILE_H) / 4, 1, 0, 1)   -- the right side, as the page shows it
	else
		b.label = text(b, "Small", "text-2")
		b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.label:SetText(L["GPED_BANNER_DEFAULT"])
	end
	b.ring = Theme.Outline(b, "border", { points = 2, layer = "OVERLAY" })
	b.ring:SetAllPoints(b)
	b:SetScript("OnClick", function(self) Pages.identity.PickBanner(self.index) end)
	Widgets.Tooltip.Attach(b, function(self)
		return { self.index and L["GPED_BANNER_N"]:format(self.index) or L["GPED_BANNER_DEFAULT"],
			self.index and L["GPED_BANNER_HINT"] or L["GPED_BANNER_DEFAULT_TIP"] }
	end)
	return b
end

-- The gallery's click: `index` of Data/Banners.lua, or nil for Default (the field cleared).
function Pages.identity.PickBanner(index)
	if Editor.readOnly then return false end
	Editor:Set({ bg = index or false })
	return true
end

function Pages.identity.OnMode(p, id)
	if id == "tabard" then
		local emb, state = ns.Emblem.ReadTabard()
		if emb then Editor:Set({ emb = emb })
		else
			p.tabardState = state
			Editor:Redraw()
		end
	else
		Pages.identity.OpenDesigner(p)
	end
end

function Pages.identity.OpenDesigner(p)
	if Editor.readOnly then return end
	local fields = Editor:Fields()
	ns.EmblemDesigner:Open(fields.emb, { name = ns.Compat.Guild.GuildName(),
		onDone = function(emb) Editor:Set({ emb = emb }) end,
		reset = function()
			local rec = held()
			return ns.Emblems.Reset(rec and rec.emb, (ns.Emblem.ReadTabard(true)))
		end })
end

function Pages.identity.Fill(p, fields)
	local name = ns.Compat.Guild.GuildName()
	p.name:SetText(name and (tostring(name):gsub("|", "||")) or L["GPED_GUILD_NAME_UNKNOWN"])
	setBox(p.sub, fields.sub)
	local st = M().TextStats(fields.sub, M().SubMax())
	say(p.subCount, st.text, st.over and "err" or "text-3")
	local emb = ns.Emblems.Sanitize(fields.emb)
	p.emblem:SetEmblem(emb, name)
	p.filling = true
	if emb and emb.t == ns.Emblems.TABARD then p.mode:Select("tabard") elseif emb then p.mode:Select("custom") else p.mode:Clear() end
	p.filling = nil
	local line
	if not emb then line = L["GPED_EMB_NONE"]
	elseif emb.t == ns.Emblems.TABARD then
		local now, state = ns.Emblem.ReadTabard(true)
		line = (now and not ns.Emblems.Equal(now, emb)) and L["GPED_EMB_TABARD_CHANGED"] or L["GPED_EMB_FROM_TABARD"]
		if not now and state == "none" then line = L["GPED_EMB_TABARD_GONE"] end
	else line = L["GPED_EMB_DESIGNED"] end
	if p.tabardState == "pending" then line = L["GPED_EMB_TABARD_PENDING"]
	elseif p.tabardState == "none" or p.tabardState == "noguild" then line = L["GPED_EMB_TABARD_NONE"] end
	p.tabardState = nil
	say(p.embState, line, "text-2")
	p.sub:SetEnabled(not Editor.readOnly)
	p.mode:SetEnabled(not Editor.readOnly)
	p.design:SetEnabled(not Editor.readOnly)
	Pages.identity.FillLogo(p)
	local chosen = ns.Banners.Index(fields.bg)
	for _, tile in ipairs(p.tiles) do
		Theme.Tint(tile.ring, tile.index == chosen and "control-active" or "border")
		tile:SetEnabled(not Editor.readOnly)
	end
	return p.bottom
end

-- About ---------------------------------------------------------------------------------------------------------------
Pages.about = {}
function Pages.about.Build(p)
	local y = label(p, "GPED_DESC", 0, "GPED_DESC_HINT")
	p.desc = area(p, function(value)
		local cut, changed = M().Clamp(value, M().DescMax(), M().DescLines())
		if changed then p.desc.edit:SetText(cut) end
		Editor:Set({ desc = cut ~= "" and cut or false })
	end)
	p.desc:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.desc:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.desc:SetHeight(Editor.DESC_HEIGHT)
	p.descCount = text(p, "Small", "text-3")
	p.descCount:SetPoint("TOPRIGHT", p.desc, "BOTTOMRIGHT", 0, -4)
	y = y + Editor.DESC_HEIGHT + 20 + Editor.GAP
	-- the languages (#395, #406): check boxes, any number of them, no main one; the game's language first
	p.langY = label(p, "GPED_LANG", y, "GPED_LANG_HINT")
	p.langs = chipRow(p, function(id)
		local patch = M().ToggleLanguage(Editor:Fields(), id)
		if patch then Editor:Set(patch) end
	end)
	p.langs:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -p.langY)
	p.boxes = { p.desc }
	Widgets.FormKeys(p.boxes)
end

function Pages.about.Fill(p, fields, width)
	if p.desc.edit:GetText() ~= (fields.desc or "") then p.desc.edit:SetText(fields.desc or "") end
	local st = M().TextStats(fields.desc, M().DescMax(), M().DescLines())
	local short = st.chars > 0 and st.chars < M().DESC_MIN
	say(p.descCount, st.text, st.over and "err" or (short and "warn" or "text-3"))
	local items = {}
	for _, l in ipairs(M().Languages(fields)) do
		items[#items + 1] = { id = l.id, text = l.text, on = l.on, enabled = not Editor.readOnly }
	end
	p.langs:SetItems(items)
	local h = p.langs:Place(width)
	p.desc.edit:EnableKeyboard(not Editor.readOnly)
	return p.langY + h
end

-- Activity ------------------------------------------------------------------------------------------------------------
Pages.activity = {}
function Pages.activity.Build(p)
	local y = label(p, "GPED_PACE", 0)
	local paces = {}
	for v = 1, E().PACE_COUNT do paces[v] = { id = v, text = E().PaceLabel(v) } end
	p.pace = Widgets.Segmented(p, paces, function(id) if not p.filling then Editor:Set({ pace = id }) end end)
	p.pace:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.paceTip = text(p, "Small", "text-2", 3)
	p.paceTip:SetPoint("TOPLEFT", p.pace, "BOTTOMLEFT", 0, -6)
	p.paceTip:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	y = y + 32 + 40 + Editor.GAP
	p.tagsY = label(p, "GPED_TAGS", y, "GPED_TAGS_HINT")
	p.tags = chipRow(p, function(id)
		local list, what = M().ToggleTag(M().Tags(Editor:Fields()), id)
		if what == "full" then
			Editor.status = { text = L["GPED_TAGS_FULL"], token = "warn" }
			Editor:Redraw()
			return
		end
		Editor:Set({ tags = #list > 0 and list or false })
	end)
	p.tags:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -p.tagsY)
	-- the rest is placed under the activities in Fill (their height changes with the width)
	p.daysLabel = text(p, "H2", "text-1")
	p.daysLabel:SetText(L["GPED_DAYS"])
	p.days = chipRow(p, function(d)
		local s = Pages.activity.Local(p)
		s.days = M().ToggleDay(s.days, d)
		Pages.activity.Store(p, s)
	end)
	p.timeLabel = text(p, "H2", "text-1")
	p.timeLabel:SetText(L["GPED_TIME"])
	p.allDayLabel = text(p, "Body", "text-1")
	p.allDayLabel:SetText(L["GPED_ALL_DAY"])
	p.allDay = Widgets.Switch(p, { onChange = function(on)
		if p.filling then return end
		local s = Pages.activity.Local(p)
		s.allDay = on
		if not on then s.from, s.to = nil, nil end
		Pages.activity.Store(p, s)
	end })
	p.fromLabel = text(p, "Small", "text-2")
	p.fromLabel:SetText(L["GPED_FROM"])
	p.from = Widgets.Select(p, { width = 110, placeholder = "--:--", choices = M().TimeChoices(), onSelect = function(id)
		if p.filling then return end
		local s = Pages.activity.Local(p)
		s.from, s.allDay = id, false
		Pages.activity.Store(p, s)
	end })
	p.toLabel = text(p, "Small", "text-2")
	p.toLabel:SetText(L["GPED_TO"])
	p.to = Widgets.Select(p, { width = 110, placeholder = "--:--", choices = M().TimeChoices(), onSelect = function(id)
		if p.filling then return end
		local s = Pages.activity.Local(p)
		s.to, s.allDay = id, false
		Pages.activity.Store(p, s)
	end })
	p.clearTime = Widgets.Button(p, { text = L["GPED_TIME_CLEAR"], style = "text", dense = true, onClick = function()
		local s = Pages.activity.Local(p)
		s.from, s.to, s.allDay = nil, nil, false
		Pages.activity.Store(p, s)
	end })
	p.zone = text(p, "Small", "text-3", 2)
end

-- The schedule in the officer's own time, with a half-chosen window (a start without an end is not stored yet).
function Pages.activity.Local(p)
	local s = M().Schedule(Editor:Fields(), Editor.Offset())
	return { days = s.days, allDay = s.allDay, from = p.pendingFrom or s.from, to = p.pendingTo or s.to }
end

function Pages.activity.Store(p, s)
	if (s.from == nil) ~= (s.to == nil) and not s.allDay then p.pendingFrom, p.pendingTo = s.from, s.to
	else p.pendingFrom, p.pendingTo = nil, nil end
	Editor:Set(M().SchedulePatch(s, Editor.Offset()))
end

function Editor.Offset() return Editor.offset or M().LocalOffset() end

function Pages.activity.Fill(p, fields, width)
	local clean = M().Clean(fields)
	p.filling = true
	if clean.pace then p.pace:Select(clean.pace) else p.pace:Clear() end
	say(p.paceTip, clean.pace and E().PaceTip(clean.pace) or L["GPED_PACE_HINT"], "text-2")
	local tags = M().Tags(fields)
	local items = {}
	for _, id in ipairs(M().Offered(fields)) do
		local n = M().TagNumber(tags, id)
		items[#items + 1] = { id = id, text = n and (n .. ". " .. E().ActivityLabel(id)) or E().ActivityLabel(id), on = n ~= nil,
			enabled = not Editor.readOnly and (n ~= nil or #tags < E().MAX_TAGS) }
	end
	p.tags:SetItems(items)
	local y = p.tagsY + p.tags:Place(width) + Editor.GAP
	p.daysLabel:ClearAllPoints()
	p.daysLabel:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	y = y + Editor.LABEL
	local s = Pages.activity.Local(p)
	local days = {}
	for d = 1, 7 do
		days[d] = { id = d, text = M().DayShort(d), tip = M().DayLong(d), on = floor(s.days / 2 ^ (d - 1)) % 2 == 1,
			enabled = not Editor.readOnly }
	end
	p.days:SetItems(days)
	p.days:ClearAllPoints()
	p.days:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	y = y + p.days:Place(width) + Editor.GAP
	p.timeLabel:ClearAllPoints()
	p.timeLabel:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	y = y + Editor.LABEL + 4
	p.allDay:ClearAllPoints()
	p.allDay:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.allDayLabel:ClearAllPoints()
	p.allDayLabel:SetPoint("LEFT", p.allDay, "RIGHT", 8, 0)
	p.allDay:SetOn(s.allDay, true)
	y = y + 32 + 6
	p.fromLabel:ClearAllPoints()
	p.fromLabel:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y - 9)
	p.from:ClearAllPoints()
	p.from:SetPoint("LEFT", p.fromLabel, "RIGHT", 8, 0)
	p.toLabel:ClearAllPoints()
	p.toLabel:SetPoint("LEFT", p.from, "RIGHT", 12, 0)
	p.to:ClearAllPoints()
	p.to:SetPoint("LEFT", p.toLabel, "RIGHT", 8, 0)
	p.clearTime:ClearAllPoints()
	p.clearTime:SetPoint("LEFT", p.to, "RIGHT", 8, 0)
	choose(p.from, s.from)
	choose(p.to, s.to)
	y = y + 32 + 6
	local zone = L["GPED_TIME_ZONE"]:format(M().OffsetText(Editor.Offset()))
	if clean.t0 and clean.t1 and clean.t0 ~= clean.t1 then
		zone = ns.Locales.Sentences(zone, L["GPED_TIME_STORED"]:format(M().FormatMinutes(clean.t0), M().FormatMinutes(clean.t1)))
	elseif p.pendingFrom or p.pendingTo then
		zone = ns.Locales.Sentences(zone, L["GPED_TIME_HALF"])
	end
	p.zone:ClearAllPoints()
	p.zone:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.zone:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	say(p.zone, zone, "text-3")
	p.filling = nil
	local off = Editor.readOnly
	p.pace:SetEnabled(not off); p.allDay:SetEnabled(not off); p.from:SetEnabled(not off and not s.allDay)
	p.to:SetEnabled(not off and not s.allDay); p.clearTime:SetEnabled(not off)
	return y + 32
end

-- Recruitment ---------------------------------------------------------------------------------------------------------
Pages.recruitment = {}
Editor.CELL = 32
Editor.CLASS_COL = 150

Editor.SPEC = 22

-- The two choices (#395): Recruiting and Not recruiting, each with its icon (ProfileEditorModel.STATUS_ICONS); the badge
-- the profile will show beside them (green open, yellow selected classes, red closed), word and colour together.
function Pages.recruitment.Build(p)
	local y = label(p, "GPED_STATUS", 0)
	p.choices = {}
	local prev
	for i, v in ipairs(M().STATUS_ORDER) do
		local key = v == 0 and "closed" or "recruiting"
		local c = Widgets.Chip(p, { text = L["GPED_STATUS_" .. v], icon = M().STATUS_ICONS[key], onClick = function()
			if p.filling or Editor.readOnly then return end
			local patch = M().StatusPatch(Editor:Fields(), v, M().Faction())
			if patch then Editor:Set(patch) end
		end })
		c.rec = v
		if prev then c:SetPoint("LEFT", prev, "RIGHT", 8, 0) else c:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y) end
		p.choices[i] = c
		prev = c
	end
	p.badge = Widgets.Badge(p, "", "ok")
	p.badge:SetPoint("LEFT", prev, "RIGHT", 16, 0)
	p.badgeIcon = Widgets.Icon(p, nil, 16, "ok")
	p.badgeIcon:SetPoint("LEFT", p.badge, "RIGHT", 6, 0)
	y = y + 32 + Editor.GAP
	p.lookY = y
	p.lookTitle = text(p, "H2", "text-1")
	p.lookTitle:SetText(L["GPED_LOOKING"])
	p.lookHint = text(p, "Small", "text-2", 3)
	p.lookHint:SetText(L["GPED_LOOKING_HINT"])
	-- the header of the grid: Tank, Healer, DPS, each with its icon and name (never the icon alone, ui-style §10.3)
	p.heads = {}
	for i, col in ipairs(M().RoleColumns()) do
		local h = text(p, "Small", "text-2")
		h:SetText(col.text)
		p.heads[i] = h
	end
	p.rows = {}
	p.newbLabel = text(p, "Body", "text-1")
	p.newbLabel:SetText(L["GPED_NEWB"])
	p.newb = Widgets.Switch(p, { onChange = function(on) if not p.filling then Editor:Set({ newb = on and true or false }) end end })
	Widgets.Tooltip.Attach(p.newb, L["GPED_NEWB_TIP"])
end

local ROLE_ICON_OF = { tank = "tank", healer = "healer", damage = "dps" }

local function gridRow(p, i)
	local row = p.rows[i]
	if row then return row end
	row = CreateFrame("Frame", nil, p)
	row:SetHeight(Editor.CELL)
	row.name = Widgets.Button(row, { text = "", style = "text", dense = true, onClick = function(b)
		local want = M().ToggleClass(M().Want(Editor:Fields(), M().Faction()), row.classID, M().Faction())
		Editor:Set(M().WantPatch(Editor:Fields(), want, M().Faction()))
	end })
	row.name:SetPoint("LEFT", row, "LEFT", -12, 0)
	Widgets.Tooltip.Attach(row.name, function() return L["GPED_CLASS_ALL_TIP"] end)
	row.cells = {}
	for j, col in ipairs(M().RoleColumns()) do
		local icon = ns.Assets.RoleIcon(ROLE_ICON_OF[col.key])
		local c = Widgets.Chip(row, { icon = icon, round = true, filled = true, onClick = function()
			local want = M().ToggleRole(M().Want(Editor:Fields(), M().Faction()), row.classID, col.mask, M().Faction())
			Editor:Set(M().WantPatch(Editor:Fields(), want, M().Faction()))
		end })
		c:SetPoint("LEFT", row, "LEFT", Editor.CLASS_COL + (j - 1) * (Editor.CELL + 40), 0)
		c.mask, c.column = col.mask, col.text   -- not `label`: that is the chip's own text
		Widgets.Tooltip.Attach(c, function(chip)
			local state = chip.state == "on" and L["GPED_CELL_ON"] or (chip.state == "blocked" and L["GPED_CELL_BLOCKED"] or L["GPED_CELL_OFF"])
			return { (row.className or "") .. " · " .. chip.column, state }
		end)
		row.cells[j] = c
	end
	-- the icons of the specs the ticked roles mean (#395, shown only: the record keeps the roles, SPEC-10 Q246)
	row.specs = {}
	for k = 1, 3 do
		local holder = CreateFrame("Frame", nil, row)
		holder:SetSize(Editor.SPEC, Editor.SPEC)
		holder:SetPoint("LEFT", row, "LEFT", Editor.CLASS_COL + #M().RoleColumns() * (Editor.CELL + 40) + (k - 1) * (Editor.SPEC + 4), 0)
		holder.tex = holder:CreateTexture(nil, "ARTWORK")
		holder.tex:SetAllPoints(holder)
		holder:EnableMouse(true)
		Widgets.Tooltip.Attach(holder, function(self) return self.tip end)
		holder:Hide()
		row.specs[k] = holder
	end
	p.rows[i] = row
	return row
end

local function fillSpecs(row, specs)
	local BS = ns.BuildsShell
	for k, holder in ipairs(row.specs) do
		local sp = specs[k]
		local path = sp and BS and BS.SpecIcon and BS.SpecIcon(sp.file, sp.tree) or nil
		if path then
			holder.tex:SetTexture(path)
			holder.tip = { sp.name, L["GPED_ROLE_" .. sp.role:upper()] }
			holder:Show()
		else
			holder:Hide()
		end
	end
end

function Pages.recruitment.Fill(p, fields, width)
	local faction = M().Faction()
	p.filling = true
	local status = M().Status(fields)
	local recruiting = M().Recruiting(fields)
	for _, c in ipairs(p.choices) do
		c:SetSelected(recruiting ~= nil and (c.rec == 0) == (recruiting == false))
		c:SetEnabled(not Editor.readOnly)
	end
	local badge = M().Badge(status)
	p.badge:SetShown(badge ~= nil)
	p.badgeIcon:SetShown(badge ~= nil)
	if badge then
		p.badge:SetBadge(badge.text, badge.tone)
		ns.Assets.SetIcon(p.badgeIcon, badge.icon, true)
		Theme.Tint(p.badgeIcon, badge.tone)
	end
	p.filling = nil
	local y = p.lookY
	local showGrid = recruiting == true
	p.lookTitle:SetShown(showGrid)
	p.lookHint:SetShown(showGrid)
	for _, h in ipairs(p.heads) do h:SetShown(showGrid) end
	local classes = M().GridClasses(faction)
	if showGrid then
		p.lookTitle:ClearAllPoints()
		p.lookTitle:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
		y = y + Editor.LABEL
		p.lookHint:ClearAllPoints()
		p.lookHint:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
		p.lookHint:SetPoint("RIGHT", p, "RIGHT", 0, 0)
		y = y + 30
		for i, h in ipairs(p.heads) do
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", p, "TOPLEFT", Editor.CLASS_COL + (i - 1) * (Editor.CELL + 40), -y)
		end
		y = y + 20
		local want = M().Want(fields, faction)
		for i, c in ipairs(classes) do
			local row = gridRow(p, i)
			row.classID, row.className = c.id, c.name
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
			row:SetPoint("RIGHT", p, "RIGHT", 0, 0)
			row.name:SetLabel(c.name)
			for _, cell in ipairs(row.cells) do
				local state = M().Cell(want, c.id, cell.mask)
				cell.state = state
				cell:SetSelected(state == "on")
				cell:SetEnabled(state ~= "blocked" and not Editor.readOnly)
			end
			fillSpecs(row, M().SpecsFor(c.id, want[c.id]))
			row.name:SetEnabled(not Editor.readOnly)
			row:Show()
			y = y + Editor.CELL + 4
		end
	end
	for i = (showGrid and #classes or 0) + 1, #p.rows do p.rows[i]:Hide() end
	y = y + Editor.GAP
	p.newb:ClearAllPoints()
	p.newb:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.newbLabel:ClearAllPoints()
	p.newbLabel:SetPoint("LEFT", p.newb, "RIGHT", 8, 0)
	p.newb:SetOn(M().Clean(fields).newb == true, true)
	p.newb:SetEnabled(not Editor.readOnly)
	return y + 32
end

-- Requirements --------------------------------------------------------------------------------------------------------
Pages.requirements = {}
function Pages.requirements.Build(p)
	local y = label(p, "GPED_MIN_LEVEL", 0, "GPED_MIN_LEVEL_HINT")
	p.level = Widgets.EditBox(p, { width = 80, dense = true, maxLetters = 3, onChange = function(value, user)
		if not user then return end
		local n, what = M().ParseItemLevel(value)
		if what == "empty" then Editor:Set({ minL = false })
		elseif n then Editor:Set(M().LevelPatch(n)) end
	end, onEnter = function() p.level:ClearFocus() end })
	p.level:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.levelNote = text(p, "Small", "text-3")
	p.levelNote:SetPoint("LEFT", p.level, "RIGHT", 10, 0)
	y = y + 36 + Editor.GAP
	y = label(p, "GPED_MIN_ILVL", y, "GPED_MIN_ILVL_HINT")
	p.ilvl = Widgets.EditBox(p, { width = 80, dense = true, maxLetters = 3, onChange = function(value, user)
		if not user then return end
		local n, what = M().ParseItemLevel(value)
		if what == "empty" then Editor:Set({ minI = false })
		elseif n then Editor:Set(M().ItemLevelPatch(n)) end
	end, onEnter = function() p.ilvl:ClearFocus() end })
	p.ilvl:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	y = y + 36 + Editor.GAP
	y = label(p, "GPED_NOTE", y, "GPED_NOTE_HINT")
	p.note = Widgets.EditBox(p, { dense = true, maxLetters = 480, onChange = function(value, user)
		if not user then return end
		local cut = M().Clamp(value, M().NoteMax())
		Editor:Set({ note = cut ~= "" and cut or false })
	end, onEnter = function() p.note:ClearFocus() end })
	p.note:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.note:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.noteCount = text(p, "Small", "text-3")
	p.noteCount:SetPoint("TOPRIGHT", p.note, "BOTTOMRIGHT", 0, -4)
	p.bottom = y + 36 + 20
	p.boxes = { p.level, p.ilvl, p.note }
	Widgets.FormKeys(p.boxes)
end

function Pages.requirements.Fill(p, fields)
	local r = M().Requirements(fields)
	if not p.level.edit:HasFocus() then setBox(p.level, r.hasLevel and tostring(r.level) or "") end
	if not p.ilvl.edit:HasFocus() then setBox(p.ilvl, r.hasItemLevel and tostring(r.itemLevel) or "") end
	say(p.levelNote, L["GPED_MAX_LEVEL"]:format(M().MaxLevel()), "text-3")
	setBox(p.note, fields.note)
	local st = M().TextStats(fields.note, M().NoteMax())
	say(p.noteCount, st.text, st.over and "err" or "text-3")
	for _, b in ipairs(p.boxes) do b:SetEnabled(not Editor.readOnly) end
	return p.bottom
end

-- Contact -------------------------------------------------------------------------------------------------------------
Pages.contact = {}
function Pages.contact.Build(p)
	local y = label(p, "GPED_DISCORD", 0, "GPED_DISCORD_HINT")
	p.disc = Widgets.EditBox(p, { dense = true, maxLetters = M().DISCORD_TYPED_MAX, placeholder = L["GPED_DISCORD_PLACEHOLDER"],
		onChange = function(value, user)
			if not user then return end
			local check = M().DiscordCheck(value)
			if check.state == "empty" then Editor:Set({ disc = false })
			else Editor:Set({ disc = value }) end
		end, onEnter = function()
			local check = M().DiscordCheck(p.disc:GetText())
			if check.state == "ok" and check.replace then Editor:Set({ disc = check.code }) end
			p.disc:ClearFocus()
		end })
	p.disc:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.disc:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.discState = text(p, "Small", "text-2", 2)
	p.discState:SetPoint("TOPLEFT", p.disc, "BOTTOMLEFT", 0, -6)
	p.discState:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	y = y + 36 + 34 + Editor.GAP
	p.noNames = text(p, "Small", "text-2", 4)
	p.noNames:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.noNames:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.noNames:SetText(L["GPED_NO_NAMES"])
	p.partState = text(p, "Small", "text-2", 2)
	p.partState:SetPoint("TOPLEFT", p.noNames, "BOTTOMLEFT", 0, -10)
	p.partState:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	p.bottom = y + 110
	p.boxes = { p.disc }
	Widgets.FormKeys(p.boxes)
end

function Pages.contact.Fill(p, fields)
	if not p.disc.edit:HasFocus() then setBox(p.disc, fields.disc) end
	local check = M().DiscordCheck(fields.disc or "")
	if check.state == "ok" then say(p.discState, L["GPED_DISCORD_OK"]:format(M().DiscordLink(check.code)), "ok")
	elseif check.state == "bad" then say(p.discState, L["GPED_DISCORD_BAD_" .. check.reason:upper()], "err")
	else say(p.discState, L["GPED_DISCORD_EMPTY"], "text-3") end
	say(p.partState, M().PartOn(fields, "contact") and L["GPED_CONTACT_ON"] or L["GPED_CONTACT_OFF"], "text-2")
	p.disc:SetEnabled(not Editor.readOnly)
	return p.bottom
end

-- Publish: the switches of the parts, the checklist, Take back --------------------------------------------------------
Pages.publish = {}
Editor.ICON_OF = { ok = "check", todo = "fiber_manual_record", bad = "close", optional = "info" }
Editor.TOKEN_OF = { ok = "ok", todo = "warn", bad = "err", optional = "text-3" }

function Pages.publish.Build(p)
	p.state = text(p, "BodyMedium", "text-1", 2)
	p.state:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.state:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	local y = 44
	y = label(p, "GPED_PARTS", y, "GPED_PARTS_HINT")
	p.parts = {}
	for i, part in ipairs(GP().PARTS) do
		local row = CreateFrame("Frame", nil, p)
		row:SetHeight(44)
		row:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", p, "RIGHT", 0, 0)
		row.switch = Widgets.Switch(row, { onChange = function(on)
			if p.filling then return end
			local patch = M().PartPatch(Editor:Fields(), part.key, on)
			if patch then Editor:Set(patch) end
		end })
		row.switch:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
		row.name = text(row, "Body", "text-1")
		row.name:SetPoint("TOPLEFT", row.switch, "TOPRIGHT", 10, -2)
		row.name:SetText(GP().PartLabel(part.key))
		row.what = text(row, "Small", "text-3")
		row.what:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
		row.what:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.what:SetText(L["GPED_PART_TIP_" .. part.key:upper()])
		Widgets.Tooltip.Attach(row.switch, function()
			return { GP().PartLabel(part.key), L["GPED_PART_TIP_" .. part.key:upper()] }
		end)
		row.key = part.key
		p.parts[i] = row
		y = y + 44
	end
	-- the realm catalogue, under the parts (M24.6): only with the switch `catalog`
	if GC() and GC().Enabled() then
		local row = CreateFrame("Frame", nil, p)
		row:SetHeight(44)
		row:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", p, "RIGHT", 0, 0)
		row.switch = Widgets.Switch(row, { onChange = function(on)
			if not p.filling then Editor:SetCatalog(on) end
		end })
		row.switch:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
		if row.switch.SetMotionScriptsWhileDisabled then row.switch:SetMotionScriptsWhileDisabled(true) end   -- the tooltip
		row.name = text(row, "Body", "text-1")
		row.name:SetPoint("TOPLEFT", row.switch, "TOPRIGHT", 10, -2)
		row.name:SetText(L["GPED_CATALOG"])
		row.what = text(row, "Small", "text-3")
		row.what:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
		row.what:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		Widgets.Tooltip.Attach(row.switch, function() return { L["GPED_CATALOG"], L["GPED_CATALOG_TIP"] } end)
		p.catalog = row
		y = y + 44
	end
	y = y + Editor.GAP
	y = label(p, "GPED_CHECKLIST", y)
	p.checkY = y
	p.items = {}
	p.takeBack = Widgets.Button(p, { confirm = true, text = L["GPED_TAKE_BACK"], style = "outlined", dense = true,
		onClick = function() Editor:TakeBack() end })
end

local function checkRow(p, i)
	local row = p.items[i]
	if row then return row end
	row = CreateFrame("Frame", nil, p)
	row:SetHeight(28)
	row.icon = Widgets.Icon(row, "check", 18, "ok")
	row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label = text(row, "Body", "text-1")
	row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.state = text(row, "Small", "text-2")
	row.state:SetPoint("LEFT", row.label, "RIGHT", 8, 0)
	row.go = Widgets.Button(row, { text = "", style = "text", dense = true, onClick = function() Editor:GoStep(row.step) end })
	row.go:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	Widgets.Tooltip.Attach(row, function() return row.hint end)
	p.items[i] = row
	return row
end

function Pages.publish.Fill(p, fields)
	local rec = held()
	local line
	if demo() then line = L["GPED_STATE_DEMO"]
	elseif rec and rec.on then
		line = L["GPED_STATE_PUBLISHED"]:format(M().DayText(rec.first), M().AgeText(now() - (rec.upd or rec.first or now())))
	elseif rec then line = L["GPED_STATE_TAKEN_BACK"]
	else line = L["GPED_STATE_NEW"] end
	say(p.state, line, "text-1")
	p.filling = true
	for _, row in ipairs(p.parts) do
		row.switch:SetOn(M().PartOn(fields, row.key), true)
		row.switch:SetEnabled(row.key ~= "identity" and not Editor.readOnly)
	end
	if p.catalog then
		local published = not demo() and GP():IsPublished()
		p.catalog.switch:SetOn(not demo() and GC():On(), true)
		p.catalog.switch:SetEnabled(published and not Editor.readOnly and GC():CanWrite())
		p.catalog.what:SetText(L[(published or demo()) and "GPED_CATALOG_WHAT" or "GPED_CATALOG_NEED"])
	end
	p.filling = nil
	local view = M().View(fields)
	local y = p.checkY
	for i, it in ipairs(view.items) do
		local row = checkRow(p, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", p, "RIGHT", 0, 0)
		ns.Assets.SetIcon(row.icon, Editor.ICON_OF[it.state], it.state == "ok")
		Theme.Tint(row.icon, Editor.TOKEN_OF[it.state])
		row.label:SetText(it.text)
		say(row.state, L["GPED_ITEM_" .. it.state:upper()], Editor.TOKEN_OF[it.state] == "text-3" and "text-3" or "text-2")
		row.step, row.hint = it.step, it.hint
		row.go:SetLabel(L["GPED_GO"]:format(M().StepLabel(it.step)))
		row.go:SetShown(it.state == "todo" or it.state == "bad")
		row:Show()
		y = y + 30
	end
	for i = #view.items + 1, #p.items do p.items[i]:Hide() end
	y = y + Editor.GAP
	p.takeBack:ClearAllPoints()
	p.takeBack:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -y)
	p.takeBack:SetShown(rec ~= nil and rec.on == true and not Editor.readOnly)
	p.takeBack:SetLabel(Editor.armed and L["GPED_TAKE_BACK_CONFIRM"] or L["GPED_TAKE_BACK"])
	return y + 40
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function buildPreview(card)
	local pv = CreateFrame("Frame", nil, card)
	pv.parts = Theme.Panel(pv, { radius = "medium", fill = "surface-2", border = false })
	pv.title = text(pv, "H2", "text-1")
	pv.title:SetPoint("TOPLEFT", pv, "TOPLEFT", 12, -12)
	pv.title:SetText(L["GPED_PREVIEW_TITLE"])
	pv.hint = text(pv, "Small", "text-2", 2)
	pv.hint:SetPoint("TOPLEFT", pv.title, "BOTTOMLEFT", 0, -4)
	pv.hint:SetPoint("RIGHT", pv, "RIGHT", -12, 0)
	pv.hint:SetText(L["GPED_PREVIEW_HINT"])
	pv.scroll = CreateFrame("ScrollFrame", nil, pv)
	pv.scroll:SetPoint("TOPLEFT", pv, "TOPLEFT", 12, -60)
	pv.scroll:SetPoint("BOTTOMRIGHT", pv, "BOTTOMRIGHT", -12, 12)
	pv.body = CreateFrame("Frame", nil, pv.scroll)
	pv.body:SetSize(Editor.PREVIEW_WIDTH, 1)
	pv.scroll:SetScrollChild(pv.body)
	pv.scroll:EnableMouseWheel(true)
	pv.scroll:SetScript("OnMouseWheel", function(scroll, delta)
		local range = max(0, (pv.height or 0) - (scroll:GetHeight() or 0))
		scroll:SetVerticalScroll(min(range, max(0, (scroll:GetVerticalScroll() or 0) - delta * Editor.WHEEL)))
	end)
	-- the banner the guild page will show (M20.7): the picture, or the page's colour for Default
	pv.banner = CreateFrame("Frame", nil, pv.body)
	pv.banner:SetPoint("TOPLEFT", pv.body, "TOPLEFT", 0, 0)
	pv.banner:SetPoint("TOPRIGHT", pv.body, "TOPRIGHT", 0, 0)
	pv.banner:SetHeight(Editor.PREVIEW_BANNER)
	pv.banner.fill = Theme.Slice(pv.banner, "rr_fill_8", "surface-3", "BACKGROUND")
	pv.banner.fill:SetAllPoints(pv.banner)
	pv.banner.art = pv.banner:CreateTexture(nil, "ARTWORK")
	pv.banner.art:SetAllPoints(pv.banner)
	pv.banner.ring = Theme.Slice(pv.banner, "rr_ring_8", "border", "OVERLAY")
	pv.banner.ring:SetAllPoints(pv.banner)
	pv.emblem = ns.Emblem.Create(pv.body, 96)
	pv.emblem:SetPoint("TOPLEFT", pv.body, "TOPLEFT", 0, -(Editor.PREVIEW_BANNER + 8))
	pv.lines = {}
	return pv
end

local function previewLine(pv, i)
	local fs = pv.lines[i]
	if fs then return fs end
	local holder = CreateFrame("Frame", nil, pv.body)
	holder.fs = text(holder, "Body", "text-1", 30)
	holder.fs:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	holder.fs:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	holder:EnableMouse(true)
	Widgets.Tooltip.Attach(holder, function(h) return h.tip end)
	pv.lines[i] = holder
	return holder
end

function Editor:DrawPreview()
	local f = self.frame
	if not f then return end
	local pv = f.preview
	local answer, stats = self:Answer()
	local fields = self:Fields()
	local card = M().Card(answer, { name = ns.Compat.Guild.GuildName(), faction = M().Faction(), now = now(),
		offset = Editor.Offset() })
	self.previewCard = card
	local statsNote = M().PartOn(fields, "members") and not (answer and answer.st)
	local lines = Editor.PreviewLines(card, { now = now(), statsNote = statsNote })
	self.previewLines = lines
	local width = max(120, (pv.scroll:GetWidth() or Editor.PREVIEW_WIDTH))
	pv.body:SetWidth(width)
	-- the logo the guild shows now (#401): what an outsider gets, not the code still in the box
	pv.emblem:SetEmblem(card and card.emb, ns.Compat.Guild.GuildName(), ns.GuildLogo and ns.GuildLogo:Get() or nil)
	local banner = ns.Banners.Get(answer and answer.p and answer.p.bg)
	self.previewBanner = banner and banner.key or "default"
	if banner then
		pv.banner.art:SetTexture(ns.Assets.Banner(banner.texture))
		local aspect = width / Editor.PREVIEW_BANNER
		pv.banner.art:SetTexCoord(0, 1, max(0, 0.5 - 2 / aspect), min(1, 0.5 + 2 / aspect))
		pv.banner.art:Show()
	else
		pv.banner.art:Hide()
	end
	local y = Editor.PREVIEW_BANNER + 8 + 96 + 4
	for i, line in ipairs(lines) do
		local h = previewLine(pv, i)
		h.fs:SetFontObject(Theme.Font(line.font))
		Theme.Text(h.fs, line.token)
		h.fs:SetText(line.text)
		h.tip = line.tip
		y = y + (line.gap or 4)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", pv.body, "TOPLEFT", 0, -y)
		h:SetWidth(width)
		local height = max(14, floor((h.fs:GetStringHeight() or 14) + 0.5))
		h:SetHeight(height)
		h:Show()
		y = y + height
	end
	for i = #lines + 1, #pv.lines do pv.lines[i]:Hide() end
	pv.height = y + 8
	pv.body:SetHeight(pv.height)
end

function Editor:Build(f, officers)
	self.frame = f
	self.officers = officers
	f.menu = Widgets.SideMenu(f, function(id) Editor:GoStep(id) end)
	f.menu:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -4)
	f.menu:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.menu, "TOPRIGHT", 12, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	local pad = Editor.PAD
	-- the form: the page's title and help, then the page in a scroll frame
	f.form = CreateFrame("Frame", nil, f.card)
	f.heading = text(f.form, "H1", "text-1")
	f.heading:SetPoint("TOPLEFT", f.form, "TOPLEFT", 0, 0)
	f.ready = text(f.form, "Small", "text-3")
	f.ready:SetPoint("TOPRIGHT", f.form, "TOPRIGHT", 0, -2)
	f.help = text(f.form, "Small", "text-2", 3)
	f.help:SetPoint("TOPLEFT", f.heading, "BOTTOMLEFT", 0, -6)
	f.help:SetPoint("RIGHT", f.form, "RIGHT", 0, 0)
	f.scroll = CreateFrame("ScrollFrame", nil, f.form)
	f.scroll:SetPoint("TOPLEFT", f.form, "TOPLEFT", 0, -64)
	f.scroll:SetPoint("BOTTOMRIGHT", f.form, "BOTTOMRIGHT", 0, 0)
	f.scroll:EnableMouseWheel(true)
	f.scroll:SetScript("OnMouseWheel", function(scroll, delta)
		local range = max(0, (Editor.pageHeight or 0) - (scroll:GetHeight() or 0))
		scroll:SetVerticalScroll(min(range, max(0, (scroll:GetVerticalScroll() or 0) - delta * Editor.WHEEL)))
	end)
	f.pages = {}
	f.preview = buildPreview(f.card)
	-- the footer: what happened, Discard changes, Preview (narrow), the main button
	f.status = text(f.card, "Small", "text-2", 2)
	f.main = Widgets.Button(f.card, { text = L["GPED_PUBLISH"], style = "filled", dense = true, onClick = function() Editor:Commit() end })
	f.main:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -pad, 10)
	Widgets.Tooltip.Attach(f.main, function() return Editor.actionReason end)
	f.discard = Widgets.Button(f.card, { text = L["GPED_DISCARD"], style = "text", dense = true, onClick = function() Editor:PressDiscard() end })
	f.discard:SetPoint("RIGHT", f.main, "LEFT", -8, 0)
	f.toggle = Widgets.Button(f.card, { text = L["GPED_SHOW_PREVIEW"], icon = "visibility", style = "tonal", dense = true,
		onClick = function()
			Editor.showPreview = not Editor.showPreview
			Editor:Layout()
			Editor:Redraw()
		end })
	f.toggle:SetPoint("RIGHT", f.discard, "LEFT", -8, 0)
	f.status:SetPoint("BOTTOMLEFT", f.card, "BOTTOMLEFT", pad, 12)
	f.status:SetPoint("RIGHT", f.toggle, "LEFT", -12, 0)
	f:SetScript("OnSizeChanged", function() Editor:Layout() Editor:Redraw() end)
	self:Load()
	self:Layout()
end

-- Under 700 points the steps are a field in the first row of the card (issue #755, step 4). Made the first time a page is narrow.
local function pickOf(f)
	if not f.pick then
		f.pick = Widgets.ListPick(f.card, function(id) Editor:GoStep(id) end)
		f.pick:SetPoint("TOPLEFT", f.card, "TOPLEFT", Editor.PAD, -Editor.PAD)
		f.pick:Follow(f.menu)
	end
	return f.pick
end

-- Places the form and the preview for the width the card has.
function Editor:Layout()
	local f = self.frame
	if not f then return end
	local width = f:GetWidth() or 0
	-- a narrow page has no menu at the left: the steps are a field in the card's first row, and the card takes the page
	local narrow = width > 0 and width < Editor.NARROW_MENU
	if f.cardNarrow ~= narrow then
		f.cardNarrow = narrow
		f.menu:SetShown(not narrow)
		if narrow then pickOf(f):Show() elseif f.pick then f.pick:Hide() end
		f.card:ClearAllPoints()
		f.card:SetPoint("TOPLEFT", narrow and f or f.menu, narrow and "TOPLEFT" or "TOPRIGHT", narrow and 0 or 12, 0)
		f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	end
	local cardW = f.card:GetWidth() or 0
	local wide = cardW == 0 or cardW >= Editor.WIDE
	self.wide = wide
	local pad = Editor.PAD
	local top = pad + (narrow and Widgets.PICK_ROW or 0)
	f.form:ClearAllPoints()
	f.preview:ClearAllPoints()
	if wide then
		f.form:SetPoint("TOPLEFT", f.card, "TOPLEFT", pad, -top)
		f.form:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -(pad + Editor.PREVIEW_WIDTH + pad), Editor.FOOTER)
		f.preview:SetPoint("TOPRIGHT", f.card, "TOPRIGHT", -pad, -top)
		f.preview:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -pad, Editor.FOOTER)
		f.preview:SetWidth(Editor.PREVIEW_WIDTH)
		f.form:Show()
		f.preview:Show()
	else
		f.form:SetPoint("TOPLEFT", f.card, "TOPLEFT", pad, -top)
		f.form:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -pad, Editor.FOOTER)
		f.preview:SetPoint("TOPLEFT", f.card, "TOPLEFT", pad, -top)
		f.preview:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -pad, Editor.FOOTER)
		f.form:SetShown(not self.showPreview)
		f.preview:SetShown(self.showPreview)
	end
	f.toggle:SetShown(not wide)
	f.toggle:SetLabel(self.showPreview and L["GPED_SHOW_FORM"] or L["GPED_SHOW_PREVIEW"])
end

local function pageFrame(f, id)
	local p = f.pages[id]
	if p then return p end
	p = CreateFrame("Frame", nil, f.scroll)
	p:SetSize(400, 1)
	Pages[id].Build(p)
	f.pages[id] = p
	return p
end

function Editor:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	if not Editor.Visible() then return end
	local fields = self:Fields()
	local view = M().View(fields)
	self.view = view
	-- the side menu: each page with its icon and the count of what is still missing there
	local items = {}
	for i, step in ipairs(M().STEPS) do
		local s = view.steps[i]
		items[i] = { id = step.id, text = M().StepLabel(step.id), icon = M().ICONS[step.id],
			badge = step.id ~= "publish" and s.count or 0 }
	end
	f.menu:SetItems(items, self.step)
	if f.pick then f.pick:Follow(f.menu) end
	-- the form
	f.heading:SetText(M().StepLabel(self.step))
	f.ready:SetText(M().ReadyText(view.ready))
	f.help:SetText(L["GPED_HELP_" .. self.step:upper()])
	local width = max(200, (f.scroll:GetWidth() or 400))
	for id, p in pairs(f.pages) do p:SetShown(id == self.step) end
	local p = pageFrame(f, self.step)
	p:SetWidth(width)
	f.scroll:SetScrollChild(p)
	p:Show()
	self.pageHeight = Pages[self.step].Fill(p, fields, width) or 0
	p:SetHeight(max(1, self.pageHeight))
	-- the preview
	self:DrawPreview()
	-- the footer
	local ctx = self:Context()
	local action = M().Action(view, ctx)
	self.action = action
	self.actionReason = action.reason
	f.main:SetLabel(action.label)
	f.main:SetEnabled(action.enabled)
	f.discard:SetShown(not self.readOnly and self.draftAt ~= nil)
	f.discard:SetLabel(L[Widgets.IsArmed(self, "discard") and "CONFIRM_BUTTON" or "GPED_DISCARD"])
	local status = self.status
	if not status then
		if self.readOnly then status = { text = demo() and L["GPED_STATE_DEMO"] or action.reason, token = "text-2" }
		elseif self.draftAt then status = { text = L["GPED_DRAFT_SAVED"]:format(M().AgeText(now() - self.draftAt)), token = "text-2" }
		elseif action.reason then status = { text = action.reason, token = "text-2" } end
	end
	say(f.status, status and status.text or "", status and status.token or "text-2")
	self.status = nil
end

---------------------------------------------------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------------------------------------------------
if ns.OfficersView then
	ns.OfficersView.AddPage(Editor.PAGE_ID, { label = L["OFF_PAGE_PROFILE"], order = 50,
		build = function(f, officers) Editor:Build(f, officers) end,
		refresh = function() Editor:Layout() Editor:Redraw() end,
		visible = Editor.Visible })
end

if ns.addon then
	ns.addon.ProfileEditor = Editor
	if ns.Bus then
		local function changed()
			-- another officer's save is not taken in silence: the draft stays, the next Save says who wrote meanwhile.
			-- Without a draft (nothing typed) the fields follow the record held now (review UI-04): else the page kept the
			-- old values, offered "Save changes" and wrote them back over the other officer's
			if Editor.fields and not Editor.readOnly and not Editor.draftAt and not Editor.conflict and not Editor.Draft() then
				Editor.fields = nil
			end
			if Editor.frame and Editor.frame:IsVisible() then Editor:Redraw() end
		end
		ns.Bus:On("GPROFILE_CHANGED", changed)
		ns.Bus:On("GCATALOG_CHANGED", function()
			if Editor.frame and Editor.frame:IsVisible() then Editor:Redraw() end
		end)
		ns.Bus:On("GLOGO_CHANGED", changed)   -- the custom logo (#401), saved here or by another officer
		ns.Bus:On("SETTINGS_CHANGED", function(key) if key == "logos" then changed() end end)
		ns.Bus:On("TABARD_UPDATED", changed)
		ns.Bus:On("DEMO_CHANGED", function() Editor.fields = nil changed() end)
		ns.Bus:On("GUILD_CHANGED", function()
			Editor.fields, Editor.conflict, Editor.armed = nil, nil, nil
			Editor.logoText, Editor.logoArmed, Editor.logoSaid = nil, nil, nil
			if ns.EmblemDesigner then ns.EmblemDesigner:Close() end
		end)
		ns.Bus:On("ROLE_CHANGED", function()
			if not Editor.Visible() and ns.EmblemDesigner then ns.EmblemDesigner:Close() end
		end)
	end
end
