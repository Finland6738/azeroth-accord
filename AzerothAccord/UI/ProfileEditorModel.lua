-- ProfileEditorModel: the rules of the public-profile editor of the officers as plain Lua, no frames (M20.3; SPEC-25 §3,
-- §4, §9.2, §11; SPEC-10 Q141-Q159). UI/ProfileEditor.lua draws what this module says; the tests run it without a client.
-- Lua 5.1 (no bit operators). Adapted from Azeroth Guild Finder (UI/EditorModel.lua, and the day and time helpers of
-- UI/BrowseModel.lua), same owner, GPL-3.0 (ADR 0018): the same steps and checklist, on Accord's record `gprofile`
-- (Data/GuildProfile.lua) instead of Guild Finder's listing. Not ported: the banners (Q148), the contact characters (DIS-06)
-- and the Guild Master's 5-minute limit (Accord counts 20 revisions an hour, Q155).
--
--   Model.STEPS / Model.ICONS                the seven pages: identity, about, activity, recruitment, requirements, contact,
--                                            publish (the part switches, the checklist, Publish)
--   Model.Strip(fields) / Clean(fields)      the fields the editor owns (GuildProfile.CONTENT and `pub`), and what saving them
--                                            would keep (GuildProfile.Sanitize)
--   Model.FromRecord(rec) / Same(a, b) / Patch(fields, patch)
--   Model.Items(fields) / View(fields)       the checklist of SPEC-25 §4: { items, steps, complete, first, ready }
--   Model.Action(view, ctx)                  the main button: { mode, label, enabled, reason, kind, step }
--   Model.Clamp / TextStats                  typed text cut to the limits as it is typed, the counters
--   Model.Languages / ToggleLanguage         the languages as check boxes, no main one (#395, #406)
--   Model.Offered / Tags / ToggleTag / TagNumber              the activities (Housing is not offered, Q157)
--   Model.LocalOffset / ToLocal / FormatMinutes / DaysText / Schedule / SchedulePatch / TimeChoices
--   Model.Status / Recruiting / Derived / StatusPatch / WantFor / Want / GridClasses / Cell / ToggleRole / ToggleClass /
--   WantCount / WantPatch / SpecsFor / Badge     two states, the badge derived from the grid, Tank / Healer / DPS (#395)
--   Model.ClampLevel / LevelPatch / ParseItemLevel / ItemLevelPatch / Requirements
--   Model.DiscordCheck / DiscordLink
--   Model.PartOn / PartPatch                 the part switches of the draft (identity always on)
--   Model.Record(fields, held, now)          the record that publishing the draft would write
--   Model.Answer(fields, held, stats, now, extra)   the answer a player outside the guild would receive for it: GuildProfile.Answer
--                                            of that record, so the live preview is drawn from the same closed list
--   Model.Card(answer, opts)                 the display fields of the profile panel (SPEC-25 §9.2), from an answer only
--   Model.DemoFields()                       the profile the demo mode shows (SPEC-25 §13)
--
-- The checklist (SPEC-25 §4), in this order, each item with the page that fixes it:
--   sub        subtitle                                            identity
--   emblem     the tabard or a designed emblem (optional: without one the panel shows the guild's initial)   identity
--   desc       description of at least 30 characters               about
--   lang       at least one language                               about
--   pace       commitment                                          activity
--   tags       1 to 3 activities                                   activity
--   looking    "Looking for" set, or recruitment closed            recruitment
--   discord    a valid code, only when something is typed in       contact
-- An item is "ok", "todo" (required, nothing there yet), "bad" (there but not valid) or "optional" (nothing to check).
-- The required items are GuildProfile.Missing: a draft this checklist calls complete is a record Publish accepts.
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.ProfileEditorModel, ns.modules = Model, ns.modules or {}
ns.modules.ProfileEditorModel = Model

local type, pairs, ipairs, tostring, tonumber, next, pcall = type, pairs, ipairs, tostring, tonumber, next, pcall
local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local concat = table.concat

local function GP() return ns.GuildProfile end
local function E() return ns.ProfileEnums end
local function N() return ns.Normalize end
local function tr(key) return ns.L and ns.L[key] or key end

Model.STEPS = {
	{ id = "identity" }, { id = "about" }, { id = "activity" }, { id = "recruitment" }, { id = "requirements" },
	{ id = "contact" }, { id = "publish" },
}
Model.COUNT = #Model.STEPS
Model.PUBLISH = Model.COUNT
-- the icon of each page in the side menu: glyphs of the atlas that have a filled variant (ui-style §9.10)
Model.ICONS = { identity = "shield", about = "info", activity = "calendar_month", recruitment = "group_add",
	requirements = "checklist", contact = "forum", publish = "campaign", raids = "dragon", numbers = "analytics" }
-- the recruitment badge (#395): the word and the icon always with the colour (docs/specs/ui-icons.md `recruit`)
Model.STATUS_ICONS = { recruiting = "check_circle", selected = "filter_alt", closed = "close" }
for i, step in ipairs(Model.STEPS) do step.index = i end

function Model.StepIndex(id)
	for i, step in ipairs(Model.STEPS) do if step.id == id then return i end end
	return nil
end
function Model.StepId(index) local s = Model.STEPS[index] return s and s.id end
function Model.StepLabel(id) return tr("GPED_STEP_" .. tostring(id):upper()) end

---------------------------------------------------------------------------------------------------------------------
-- Fields
---------------------------------------------------------------------------------------------------------------------
local function copy(v, depth)
	local t = type(v)
	if t == "string" or t == "number" or t == "boolean" then return v end
	if t ~= "table" or (depth or 0) > 4 then return nil end
	local out = {}
	for k, x in pairs(v) do
		local kt = type(k)
		if kt == "string" or kt == "number" then out[k] = copy(x, (depth or 0) + 1) end
	end
	return out
end

local function same(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, x in pairs(a) do if not same(x, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- The fields the editor owns: the content of GuildProfile.CONTENT and the mask of the parts `pub`.
function Model.Owned()
	local list = {}
	for i, f in ipairs(GP().CONTENT) do list[i] = f end
	list[#list + 1] = "pub"
	return list
end

-- A deep copy of the fields the editor owns; anything else is left out.
function Model.Strip(fields)
	local out = {}
	if type(fields) ~= "table" then return out end
	for _, name in ipairs(Model.Owned()) do
		if fields[name] ~= nil then out[name] = copy(fields[name]) end
	end
	return out
end

-- What saving these fields keeps: the content as GuildProfile.Sanitize makes it (texts cleaned, a Discord link turned
-- into its code, anything invalid left out) and `pub` as GuildProfile.Mask (identity always on).
function Model.Clean(fields)
	local raw = Model.Strip(fields)
	local pub = raw.pub
	raw.pub = nil
	local clean = GP().Sanitize(raw)
	local out = {}
	for _, f in ipairs(GP().CONTENT) do out[f] = clean[f] end
	out.pub = GP().Mask({ pub = pub })
	return out
end

-- The fields of a held record (nil: an empty draft with the default parts, Q142).
function Model.FromRecord(rec)
	local out = Model.Strip(rec)
	out.pub = GP().Mask(rec)
	return out
end

-- true when two drafts would save the same profile (a typed Discord link and its code count as the same).
function Model.Same(a, b) return same(Model.Clean(a), Model.Clean(b)) end

-- A new draft: `fields` with `patch` applied (a value `false` clears the field).
function Model.Patch(fields, patch)
	local out = Model.Strip(fields)
	for k, v in pairs(type(patch) == "table" and patch or {}) do
		if v == false then out[k] = nil else out[k] = copy(v) end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The checklist
---------------------------------------------------------------------------------------------------------------------
Model.DESC_MIN = 30

local function utf8Len(s) return s and N().Utf8Len(s) or 0 end
local function trimmed(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function item(id, state, step, hint)
	return { id = id, state = state, step = step, text = tr("GPED_CHK_" .. id:upper()), hint = hint }
end

-- The items of the checklist for `fields`, in order, and the clean fields.
function Model.Items(fields)
	local raw, clean = Model.Strip(fields), Model.Clean(fields)
	local items = {}
	items[#items + 1] = item("sub", clean.sub and "ok" or "todo", "identity")
	items[#items + 1] = item("emblem", clean.emb and "ok" or "optional", "identity",
		not clean.emb and tr("GPED_HINT_EMBLEM") or nil)
	local descLen = utf8Len(clean.desc)
	local desc
	if descLen >= Model.DESC_MIN then desc = item("desc", "ok", "about")
	elseif descLen > 0 then desc = item("desc", "bad", "about", tr("GPED_HINT_DESC"):format(descLen, Model.DESC_MIN))
	else desc = item("desc", "todo", "about") end
	desc.text = tr("GPED_CHK_DESC"):format(Model.DESC_MIN)
	items[#items + 1] = desc
	items[#items + 1] = item("lang", (clean.lang or 0) > 0 and "ok" or "todo", "about")
	items[#items + 1] = item("pace", clean.pace and "ok" or "todo", "activity")
	local kept = clean.tags and #clean.tags or 0
	local typed = type(raw.tags) == "table" and #raw.tags or 0
	if kept == 0 then
		items[#items + 1] = item("tags", typed > 0 and "bad" or "todo", "activity", typed > 0 and tr("GPED_HINT_TAGS") or nil)
	elseif kept ~= typed then
		items[#items + 1] = item("tags", "bad", "activity", tr("GPED_HINT_TAGS"))
	else
		items[#items + 1] = item("tags", "ok", "activity")
	end
	local closed = clean.rec == E().RECRUITING.CLOSED
	if closed or (clean.rec ~= nil and clean.want ~= nil) then items[#items + 1] = item("looking", "ok", "recruitment")
	else items[#items + 1] = item("looking", "todo", "recruitment", tr("GPED_HINT_LOOKING")) end
	local disc = raw.disc
	if disc == nil or (type(disc) == "string" and trimmed(disc) == "") then
		items[#items + 1] = item("discord", "optional", "contact")
	elseif type(disc) == "string" and GP().ExtractDiscordCode(disc) then
		items[#items + 1] = item("discord", "ok", "contact")
	else
		items[#items + 1] = item("discord", "bad", "contact", tr("GPED_HINT_DISCORD"))
	end
	return items, clean
end

-- The status of one page from the states of its items: "bad", "todo", "ok" or "optional".
local function combine(states)
	local seen = {}
	for _, s in ipairs(states) do seen[s] = true end
	if seen.bad then return "bad" end
	if seen.todo then return "todo" end
	if seen.ok then return "ok" end
	if seen.optional then return "optional" end
	return "ok"   -- a page with nothing to check (Requirements): its fields are all optional
end

-- The whole view: the items, the status and the count of problems of each page, how many pages are ready, whether every
-- required item is green and the first problem (where to send the officer).
function Model.View(fields)
	local items, clean = Model.Items(fields)
	local view = { items = items, clean = clean, steps = {}, complete = true, problems = 0 }
	for _, it in ipairs(items) do
		if it.state == "todo" or it.state == "bad" then
			view.complete = false
			view.problems = view.problems + 1
			if not view.first then view.first = it end
		end
	end
	local ready = 0
	for i, step in ipairs(Model.STEPS) do
		local status, count = nil, 0
		if i == Model.PUBLISH then
			status = view.complete and "ok" or "todo"
		else
			local states = {}
			for _, it in ipairs(items) do
				if it.step == step.id then
					states[#states + 1] = it.state
					if it.state == "todo" or it.state == "bad" then count = count + 1 end
				end
			end
			status = combine(states)
		end
		view.steps[i] = { id = step.id, index = i, status = status, count = count }
		if status == "ok" or status == "optional" then ready = ready + 1 end
	end
	view.ready = ready
	return view
end

function Model.ReadyText(ready) return tr("GPED_READY"):format(ready, Model.COUNT) end

---------------------------------------------------------------------------------------------------------------------
-- The main button
---------------------------------------------------------------------------------------------------------------------
-- "publish" (nothing published yet, or taken back) or "save" (a published profile), whether it can be pressed now and why
-- not. ctx: canWrite, why (GuildProfile's reason when not: "off", "guild", "demo", "authority", "rate"), published,
-- changed (the draft differs from the record held), conflict (the author who saved meanwhile, after a refused save).
-- kind of the reason: "role", "incomplete", "unchanged" or "rate"; `step` is where to send the officer ("incomplete").
function Model.Action(view, ctx)
	ctx = ctx or {}
	local mode = ctx.published and "save" or "publish"
	local action = { mode = mode, label = tr(mode == "save" and "GPED_SAVE" or "GPED_PUBLISH"), enabled = false }
	if ctx.conflict and ctx.canWrite then action.label = tr("GPED_OVERWRITE") end
	if not ctx.canWrite then
		action.kind = ctx.why == "rate" and "rate" or "role"
		action.reason = Model.Explain(ctx.why)
	elseif not view.complete then
		action.kind = "incomplete"
		action.step = view.first and view.first.step or nil
		action.reason = action.step and tr("GPED_FIX"):format(Model.StepLabel(action.step)) or tr("GPED_INCOMPLETE")
	elseif mode == "save" and not ctx.changed then
		action.kind = "unchanged"
		action.reason = tr("GPED_UNCHANGED")
	else
		action.enabled = true
	end
	return action
end

-- The sentence for a reason of GuildProfile (Save, Publish, SetPart, CanWrite).
function Model.Explain(why, extra)
	if why == "changed" then return tr("GPED_WHY_CHANGED"):format(tostring(extra or "?")) end
	if why == "incomplete" then return tr("GPED_INCOMPLETE") end
	local key = "GPED_WHY_" .. tostring(why or "authority"):upper()
	local text = ns.L and rawget(ns.L, key)
	return text or tr("GPED_WHY_OTHER")
end

---------------------------------------------------------------------------------------------------------------------
-- Typed text
---------------------------------------------------------------------------------------------------------------------
local function limits() return GP().LIMITS end
function Model.SubMax() return limits().SUB end
function Model.DescMax() return limits().DESC end
function Model.DescLines() return limits().DESC_LINES end
function Model.NoteMax() return limits().NOTE end

-- Length of `text` as it will be saved (controls removed, "|" doubled, trimmed), in UTF-8 characters.
local function cleanLen(text, multi)
	return utf8Len(GP().CleanText(text, huge, multi, huge) or "")
end

-- The text as it is typed, cut to what the profile allows: `max` characters (counted after the cleaning) and, for a
-- multi-line field, `maxLines` lines. Nothing is trimmed, so a space typed at the end stays. Returns the text and whether
-- anything was cut or removed. A single-line field (maxLines nil) also loses its line breaks.
function Model.Clamp(text, maxChars, maxLines)
	if type(text) ~= "string" then return "", text ~= nil end
	local multi = maxLines ~= nil
	local s = GP().StripControls(text, multi)
	if multi then
		local lines, n = {}, 0
		for line in (s .. "\n"):gmatch("(.-)\n") do
			n = n + 1
			if n > maxLines then break end
			lines[n] = line
		end
		s = concat(lines, "\n")
	end
	local len = cleanLen(s, multi)
	while len > maxChars do
		local keep = utf8Len(s) - (len - maxChars)
		if keep < 0 then keep = 0 end
		s = N().Utf8Sub(s, 1, keep)
		len = cleanLen(s, multi)
	end
	return s, s ~= text
end

-- What the counters show: { chars, lines, max, maxLines, over, text = "12/60" }.
function Model.TextStats(text, maxChars, maxLines)
	text = type(text) == "string" and text or ""
	local multi = maxLines ~= nil
	local s = GP().StripControls(text, multi)
	local lines = 0
	if s ~= "" then
		lines = 1
		if multi then for _ in s:gmatch("\n") do lines = lines + 1 end end
	end
	local chars = cleanLen(text, multi)
	local out = { chars = chars, lines = lines, max = maxChars, maxLines = maxLines,
		over = chars > maxChars or (maxLines ~= nil and lines > maxLines) }
	out.text = multi and tr("GPED_COUNT_LINES"):format(chars, maxChars, lines, maxLines)
		or tr("GPED_COUNT"):format(chars, maxChars)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Languages
---------------------------------------------------------------------------------------------------------------------
local function hasLang(mask, i) return floor(mask / E().LanguageBit(i)) % 2 == 1 end

-- The languages as check boxes (#395): every language, in E.LanguageOrder (the game's first, "Other" last), ticked or
-- not. No main language: `lang1` follows the lowest ticked one, for the clients up to 0.23 (SPEC-10 Q246).
function Model.Languages(fields, locale)
	local mask = Model.Clean(fields).lang or 0
	local out = {}
	for _, i in ipairs(E().LanguageOrder(locale)) do
		out[#out + 1] = { id = i, text = E().LanguageLabel(i), short = E().LanguageShort(i), on = hasLang(mask, i) }
	end
	return out
end

-- The fields to patch when language i is ticked or unticked: the mask and its lowest language (false when none is left).
function Model.ToggleLanguage(fields, i)
	local bit = E().LanguageBit(i)
	if not bit then return nil end
	local mask = Model.Clean(fields).lang or 0
	if hasLang(mask, i) then mask = mask - bit else mask = mask + bit end
	if mask <= 0 then return { lang = false, lang1 = false } end
	return { lang = mask, lang1 = E().LowestLanguage(mask) }
end

-- The choices of a language menu: { { id, text } } in E.LanguageOrder.
function Model.LanguageChoices(locale)
	local out = {}
	for _, i in ipairs(E().LanguageOrder(locale)) do out[#out + 1] = { id = i, text = E().LanguageLabel(i) } end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Activity: activities in order, days and time window
---------------------------------------------------------------------------------------------------------------------
Model.TIME_STEP = 30   -- minutes between the choices of the time menus

-- The activities as they will be saved: valid, unique, in the order picked, at most three.
function Model.Tags(fields)
	local out = {}
	for i, id in ipairs(Model.Clean(fields).tags or {}) do out[i] = id end
	return out
end

-- The activities the page offers: every one the editor offers (Housing waits for M20.6, Q157), plus one the profile
-- already carries (so that it can be taken out).
function Model.Offered(fields)
	local out, seen = {}, {}
	for _, id in ipairs(E().Offered()) do out[#out + 1] = id seen[id] = true end
	for _, id in ipairs(Model.Tags(fields)) do
		if not seen[id] then out[#out + 1] = id seen[id] = true end
	end
	return out
end

function Model.TagNumber(tags, id)
	for i, v in ipairs(tags or {}) do if v == id then return i end end
	return nil
end

-- Picks or removes activity `id`. Returns the new list and "added", "removed", "full" (a fourth one: unchanged) or
-- "invalid". Removing one renumbers the rest; the order picked is the order of importance.
function Model.ToggleTag(tags, id)
	local out = {}
	for i, v in ipairs(tags or {}) do out[i] = v end
	if not E().IsActivity(id) then return out, "invalid" end
	local at = Model.TagNumber(out, id)
	if at then
		table.remove(out, at)
		return out, "removed"
	end
	if #out >= E().MAX_TAGS then return out, "full" end
	out[#out + 1] = id
	return out, "added"
end

-- Minutes between UTC and this computer's time zone (east of Greenwich positive); a client without date() is UTC.
function Model.LocalOffset(at)
	if type(date) ~= "function" or type(time) ~= "function" then return 0 end
	at = at or time()
	local ok, offset = pcall(function()
		local utc, here = date("!*t", at), date("*t", at)
		utc.isdst = here.isdst
		return floor((time(here) - time(utc)) / 60 + 0.5)
	end)
	return ok and type(offset) == "number" and offset or 0
end

-- `days` is a 7-bit mask Monday..Sunday (bit 0 = Monday), t0/t1 minutes UTC (t0 == t1: all day). In a zone `offset`
-- minutes from UTC the start can fall on the day before or after: the days move with it, the times wrap to 0..1439.
function Model.ToLocal(days, t0, t1, offset)
	offset = tonumber(offset) or 0
	if t0 == nil or t1 == nil or t0 == t1 then return days, t0, t1 end
	local shifted = t0 + offset
	local dayShift = floor(shifted / 1440)
	local l0, l1 = shifted % 1440, (t1 + offset) % 1440
	if days and dayShift ~= 0 then
		local out = 0
		for d = 0, 6 do
			if floor(days / 2 ^ d) % 2 == 1 then out = out + 2 ^ ((d + dayShift) % 7) end
		end
		days = out
	end
	return days, l0, l1
end

function Model.FormatMinutes(m)
	m = floor(tonumber(m) or 0) % 1440
	return ("%02d:%02d"):format(floor(m / 60), m % 60)
end

Model.DAY_KEYS = { "MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN" }
function Model.DayShort(d) return tr("AVAIL_SHORT_" .. Model.DAY_KEYS[d]) end
function Model.DayLong(d) return tr("AVAIL_DAY_" .. Model.DAY_KEYS[d]) end

-- "Mon–Fri", "Wed, Sat, Sun", "Every day"; nil for no days. Three or more days in a row become a range.
function Model.DaysText(days)
	if type(days) ~= "number" or days <= 0 then return nil end
	if days >= 127 then return tr("GPED_DAYS_EVERY") end
	local on = {}
	for d = 1, 7 do on[d] = floor(days / 2 ^ (d - 1)) % 2 == 1 end
	local parts, d = {}, 1
	while d <= 7 do
		if on[d] then
			local e = d
			while e < 7 and on[e + 1] do e = e + 1 end
			if e - d >= 2 then
				parts[#parts + 1] = Model.DayShort(d) .. "–" .. Model.DayShort(e)
			else
				for i = d, e do parts[#parts + 1] = Model.DayShort(i) end
			end
			d = e + 1
		else
			d = d + 1
		end
	end
	return concat(parts, ", ")
end

-- The days and the time window in a zone `offset` minutes from UTC: { days, hasTime, allDay, from, to }.
function Model.Schedule(fields, offset)
	local clean = Model.Clean(fields)
	local out = { days = clean.days or 0, hasTime = false, allDay = false }
	if clean.t0 == nil or clean.t1 == nil then return out end
	out.hasTime = true
	if clean.t0 == clean.t1 then
		out.allDay = true
		return out
	end
	local days, from, to = Model.ToLocal(clean.days or 0, clean.t0, clean.t1, offset)
	out.days, out.from, out.to = days or 0, from, to
	return out
end

-- The fields to patch for a local schedule { days, allDay, from, to } in a zone `offset` minutes from UTC: `days` and
-- `t0`/`t1` in UTC; `false` clears a field. A window without an end or a start stores no times; start == end is all day.
function Model.SchedulePatch(sched, offset)
	sched = sched or {}
	local days = tonumber(sched.days) or 0
	if days < 0 or days > 127 or days ~= floor(days) then days = 0 end
	local patch = { days = days > 0 and days or false, t0 = false, t1 = false }
	if sched.allDay then
		patch.t0, patch.t1 = 0, 0
	elseif sched.from and sched.to then
		local from, to = floor(sched.from) % 1440, floor(sched.to) % 1440
		if from == to then
			patch.t0, patch.t1 = 0, 0
		else
			local d, t0, t1 = Model.ToLocal(days, from, to, -(tonumber(offset) or 0))
			patch.days = d > 0 and d or false
			patch.t0, patch.t1 = t0, t1
		end
	end
	return patch
end

-- The day `d` (1 Monday .. 7 Sunday) switched in a local schedule: the new mask.
function Model.ToggleDay(days, d)
	days = tonumber(days) or 0
	local bit = 2 ^ (d - 1)
	if floor(days / bit) % 2 == 1 then return days - bit end
	return days + bit
end

-- The choices of a time menu: { { id = minutes, text = "20:00" } } every TIME_STEP minutes.
function Model.TimeChoices()
	local out = {}
	for m = 0, 1439, Model.TIME_STEP do out[#out + 1] = { id = m, text = Model.FormatMinutes(m) } end
	return out
end

-- "UTC+2", "UTC-5:30", "UTC".
function Model.OffsetText(offset)
	offset = floor(tonumber(offset) or 0)
	if offset == 0 then return "UTC" end
	local sign = offset > 0 and "+" or "-"
	local a = offset < 0 and -offset or offset
	if a % 60 == 0 then return ("UTC%s%d"):format(sign, a / 60) end
	return ("UTC%s%d:%02d"):format(sign, floor(a / 60), a % 60)
end

---------------------------------------------------------------------------------------------------------------------
-- Recruitment: the status and the "Looking for" grid
---------------------------------------------------------------------------------------------------------------------
Model.ANY_CLASS = 0
Model.STATUS_ORDER = { 1, 0 }             -- Recruiting, Not recruiting: the two choices of the editor (#395); "selected
                                          -- classes" (2) is no longer chosen, it follows from the grid (Model.Derived)
Model.ANY_ROLES = 15

-- The guild's faction: the character's ("Alliance" | "Horde"), nil when the client does not say.
function Model.Faction()
	local P = ns.Compat and ns.Compat.Player
	local f = P and P.Faction and P.Faction()
	if f == "Alliance" or f == "Horde" then return f end
	return nil
end

function Model.Status(fields) return Model.Clean(fields).rec end

-- true when the draft recruits (open, or open to some classes), false when it does not, nil before a choice.
function Model.Recruiting(fields)
	local rec = Model.Status(fields)
	if rec == nil then return nil end
	return rec ~= E().RECRUITING.CLOSED
end

-- The state a recruiting guild's grid says (#395, owner 2026-12-02): OPEN when "Any class" has every role, or every class
-- of the faction has every role it can play; SOME otherwise (the yellow badge).
function Model.Derived(want, faction)
	local R = E().RECRUITING
	if type(want) ~= "table" then return R.SOME end
	if want[Model.ANY_CLASS] == Model.ANY_ROLES then return R.OPEN end
	for _, id in ipairs(E().ClassesForFaction(faction)) do
		if E().CLASS_ROLES[id] and (want[id] or 0) ~= E().ValidRoles(id) then return R.SOME end
	end
	return R.OPEN
end

-- The badge of a state: { key = "recruiting" | "selected" | "closed", tone = "ok" | "warn" | "err", icon, text }.
function Model.Badge(rec)
	local R = E().RECRUITING
	local key = rec == R.OPEN and "recruiting" or (rec == R.SOME and "selected" or (rec == R.CLOSED and "closed" or nil))
	if not key then return nil end
	return { key = key, tone = E().RECRUITING_TONE[rec], icon = Model.STATUS_ICONS[key], text = E().RecruitingLabel(rec) }
end

-- `want` reduced to what `faction` can recruit: the classes that faction plays (and class 0), with only their roles.
function Model.WantFor(want, faction)
	local out = {}
	if type(want) ~= "table" then return out end
	for id, mask in pairs(want) do
		if type(id) == "number" and type(mask) == "number"
			and (id == 0 or (E().CLASS_ROLES[id] and E().ClassInFaction(id, faction))) then
			local m = E().FilterRoles(id, mask)
			if m > 0 then out[id] = m end
		end
	end
	return out
end

function Model.Want(fields, faction) return Model.WantFor(Model.Clean(fields).want, faction) end

-- The rows of the grid: "Any class" first, then the classes of the faction: { id, file, name, valid }.
function Model.GridClasses(faction)
	local out = { { id = Model.ANY_CLASS, name = tr("GPED_ANY_CLASS"), valid = Model.ANY_ROLES } }
	for _, id in ipairs(E().ClassesForFaction(faction)) do
		local c = E().CLASS_ROLES[id]
		if c then out[#out + 1] = { id = id, file = c.key, name = E().ClassLabel(id), valid = c.roles } end
	end
	return out
end

-- The columns of the grid (#395): Tank, Healer and DPS; DPS is the Melee and Ranged bits together.
function Model.RoleColumns()
	local out = {}
	for _, g in ipairs(E().ROLE_GROUPS) do
		out[#out + 1] = { key = g.key, mask = g.mask, text = tr("GPED_ROLE_" .. g.key:upper()) }
	end
	return out
end

local function validMask(mask)
	if type(mask) ~= "number" then return false end
	if E().RoleLabel(mask) then return true end
	for _, g in ipairs(E().ROLE_GROUPS) do if g.mask == mask then return true end end
	return false
end

-- "on" (any role of `mask` is wanted), "off" or "blocked" (the class plays none of them; class 0 plays every role).
function Model.Cell(want, classID, mask)
	if classID ~= 0 and E().MaskAnd(E().ValidRoles(classID), mask) == 0 then return "blocked" end
	return E().MaskAnd(type(want) == "table" and want[classID] or 0, mask) > 0 and "on" or "off"
end

-- One cell clicked: the new `want` and "added", "removed", "blocked", "class" or "invalid". `mask` is a column of
-- Model.RoleColumns (1, 2, 12) or one role bit: on, every bit of it the class can play is added; off, all are removed.
function Model.ToggleRole(want, classID, mask, faction)
	local out = Model.WantFor(want, faction)
	if type(classID) ~= "number" or not validMask(mask) then return out, "invalid" end
	if classID ~= 0 and not (E().CLASS_ROLES[classID] and E().ClassInFaction(classID, faction)) then return out, "class" end
	local state = Model.Cell(out, classID, mask)
	if state == "blocked" then return out, "blocked" end
	local have = out[classID] or 0
	local valid = classID == 0 and Model.ANY_ROLES or E().ValidRoles(classID)
	if state == "on" then
		have = have - E().MaskAnd(have, mask)
	else
		local add = E().MaskAnd(valid, mask)
		have = have + add - E().MaskAnd(have, add)
	end
	out[classID] = have > 0 and have or nil
	return out, state == "on" and "removed" or "added"
end

-- The talent trees of a class that play a role of `mask` (#395: the page shows their icons, coloured by role; the record
-- keeps the roles only, SPEC-10 Q246): { { key, tree, role = "tank" | "healer" | "damage", name } }, in tree order.
-- Class 0 and a class Data/Specs.lua does not know give none.
local ROLE_BIT = { tank = 1, healer = 2, melee = 4, ranged = 8 }
local ROLE_GROUP = { tank = "tank", healer = "healer", melee = "damage", ranged = "damage" }
function Model.SpecsFor(classID, mask)
	local out = {}
	local c = E().CLASS_ROLES[classID]
	local S = ns.Specs
	local list = c and S and S.CLASSES[c.key] or nil
	if not list or type(mask) ~= "number" then return out end
	for t, row in ipairs(list) do
		for _, role in ipairs(row[2]) do
			if E().HasRole(mask, ROLE_BIT[role]) then
				out[#out + 1] = { key = row[1], tree = t, role = ROLE_GROUP[role], file = c.key,
					name = S.Name and S.Name(row[1]) or row[1] }
				break
			end
		end
	end
	return out
end

-- Every role of a class on or off at once (a click on the class name).
function Model.ToggleClass(want, classID, faction)
	local out = Model.WantFor(want, faction)
	if type(classID) ~= "number" then return out, "class" end
	if classID ~= 0 and not (E().CLASS_ROLES[classID] and E().ClassInFaction(classID, faction)) then return out, "class" end
	local valid = classID == 0 and Model.ANY_ROLES or E().ValidRoles(classID)
	if (out[classID] or 0) == valid then
		out[classID] = nil
		return out, "removed"
	end
	out[classID] = valid
	return out, "added"
end

function Model.WantCount(want)
	local n = 0
	for _, mask in pairs(type(want) == "table" and want or {}) do if type(mask) == "number" and mask > 0 then n = n + 1 end end
	return n
end

-- The fields to patch when the grid became `want`: the map (or false when empty) and the state it says (Model.Derived);
-- a grid touched while recruitment is closed opens it. An emptied grid keeps the state (the checklist asks for a class).
function Model.WantPatch(fields, want, faction)
	local patch = { want = next(want or {}) and want or false }
	if patch.want then patch.rec = Model.Derived(want, faction or Model.Faction()) end
	return patch
end

-- The fields to patch when the choice becomes `rec` (#395: only Recruiting and Not recruiting): Not recruiting clears
-- the grid; Recruiting asks for any class and every role when the grid is empty, and takes the state the grid says.
-- The old "selected classes" (2) is taken as Recruiting. nil for another value.
function Model.StatusPatch(fields, rec, faction)
	local R = E().RECRUITING
	if rec ~= R.CLOSED and rec ~= R.OPEN and rec ~= R.SOME then return nil end
	if rec == R.CLOSED then return { rec = R.CLOSED, want = false } end
	local want = Model.Want(fields, faction)
	if next(want) == nil then
		return { rec = R.OPEN, want = { [Model.ANY_CLASS] = Model.ANY_ROLES } }
	end
	return { rec = Model.Derived(want, faction) }
end

---------------------------------------------------------------------------------------------------------------------
-- Requirements: minimum level, optional item level, note
---------------------------------------------------------------------------------------------------------------------
Model.ITEM_LEVEL_MAX = 999

function Model.MaxLevel()
	local P = ns.Compat and ns.Compat.Player
	local v = P and P.MaxLevel and P.MaxLevel()
	if type(v) == "number" and v >= 1 and v == floor(v) then return v end
	return limits().FALLBACK_MAX_LEVEL
end

function Model.ClampLevel(v)
	v = tonumber(v)
	if not v or v ~= v then return nil end
	v = floor(v + 0.5)
	if v < 1 then return 1 end
	return min(v, Model.MaxLevel())
end

-- The fields to patch for a minimum level: level 1 means "no minimum" and clears the field; nil for no number.
function Model.LevelPatch(v)
	local level = Model.ClampLevel(v)
	if not level then return nil end
	return { minL = level > 1 and level or false }
end

-- What was typed in a number box: the integer and "ok", nil and "empty", nil and "invalid", or the top and "cut".
function Model.ParseItemLevel(text)
	if type(text) ~= "string" then return nil, "invalid" end
	local s = trimmed(text)
	if s == "" then return nil, "empty" end
	if not s:match("^%d+$") then return nil, "invalid" end
	local n = tonumber(s)
	if n > Model.ITEM_LEVEL_MAX then return Model.ITEM_LEVEL_MAX, "cut" end
	return n, "ok"
end

function Model.ItemLevelPatch(n)
	n = tonumber(n)
	if not n or n ~= n or n < 1 then return { minI = false } end
	return { minI = floor(min(n, Model.ITEM_LEVEL_MAX)) }
end

function Model.Requirements(fields)
	local clean = Model.Clean(fields)
	local level, ilvl = clean.minL or 1, clean.minI or 0
	return { level = level, hasLevel = level > 1, itemLevel = ilvl, hasItemLevel = ilvl > 0, note = clean.note or "" }
end

---------------------------------------------------------------------------------------------------------------------
-- Contact: the Discord invite code (the only contact of a profile: no names, DIS-06)
---------------------------------------------------------------------------------------------------------------------
Model.DISCORD_TYPED_MAX = 120   -- a pasted link is longer than a code

-- What was typed in the Discord box: { state = "empty" | "ok" | "bad", code, replace, reason = "link" | "short" |
-- "long" | "chars" }. `replace`: the text the box shows instead (the code of a pasted link).
function Model.DiscordCheck(text)
	if type(text) ~= "string" then return { state = "bad", reason = "chars" } end
	local code, why = GP().ExtractDiscordCode(text)
	if code then return { state = "ok", code = code, replace = text ~= code and code or nil } end
	if why == "empty" then return { state = "empty" } end
	local s = trimmed(text)
	if s:find("[^ -~]") then return { state = "bad", reason = "chars" } end
	local rest = s:gsub("^[Hh][Tt][Tt][Pp][Ss]?://", ""):gsub("^[Ww][Ww][Ww]%.", "")
	local low = rest:lower()
	local candidate
	for _, prefix in ipairs({ "discord.gg/", "discord.com/invite/", "discordapp.com/invite/" }) do
		if low:sub(1, #prefix) == prefix then candidate = rest:sub(#prefix + 1):match("^([^/?#%s]*)") break end
	end
	if not candidate then
		if rest:find("[/.:]") then return { state = "bad", reason = "link" } end
		candidate = rest
	end
	if candidate:find("[^A-Za-z0-9%-]") then return { state = "bad", reason = "chars" } end
	if #candidate < limits().DISCORD_MIN then return { state = "bad", reason = "short" } end
	if #candidate > limits().DISCORD_MAX then return { state = "bad", reason = "long" } end
	return { state = "bad", reason = "chars" }
end

-- The link a code stands for, as a player outside the guild sees it (the prefix lives in GuildProfile only).
function Model.DiscordLink(code) return GP().DiscordUrl(code) end

---------------------------------------------------------------------------------------------------------------------
-- The part switches of the draft
---------------------------------------------------------------------------------------------------------------------
function Model.PartOn(fields, key) return GP().PartOn({ pub = Model.Clean(fields).pub }, key) end

-- The fields to patch when part `key` is switched; nil for an unknown part or for identity (always on).
function Model.PartPatch(fields, key, on)
	local part
	for _, p in ipairs(GP().PARTS) do if p.key == key then part = p end end
	if not part or part.bit == GP().IDENTITY then return nil end
	local mask = Model.Clean(fields).pub
	local isOn = floor(mask / part.bit) % 2 == 1
	if isOn == (on == true) then return { pub = mask } end
	return { pub = on and (mask + part.bit) or (mask - part.bit) }
end

---------------------------------------------------------------------------------------------------------------------
-- The live preview: the answer a player outside the guild would receive
---------------------------------------------------------------------------------------------------------------------
-- The record publishing the draft would write (as GuildProfile:Commit writes it): the held record's service fields, the
-- clean content, the parts of the draft, `on`; `first` kept (or now), `upd` now when the content changed.
function Model.Record(fields, held, now)
	now = floor(tonumber(now) or 0)
	local clean = Model.Clean(fields)
	local rec = { id = GP().ID, on = true, pub = clean.pub, v = GP().VERSION }
	for _, f in ipairs(GP().CONTENT) do rec[f] = clean[f] end
	local changed = true
	if type(held) == "table" then
		changed = false
		for _, f in ipairs(GP().CONTENT) do if not same(rec[f], held[f]) then changed = true break end end
		rec.first, rec.upd, rec.apps = held.first, held.upd, held.apps
	end
	rec.first = rec.first or now
	if changed or not rec.upd then rec.upd = changed and now or rec.first end
	return rec
end

-- The answer a player outside the guild would receive for the draft: GuildProfile.Answer of Model.Record, so the preview
-- is built from the same closed list of fields as the real answer (SPEC-25 §4, DIS-01).
function Model.Answer(fields, held, stats, now, extra)
	return GP().Answer(Model.Record(fields, held, now), stats, extra)
end

-- The display fields of the profile panel (SPEC-25 §9.2) from an answer { p, h, at, st }, never from a record. opts:
-- name (the guild's name, from the game), faction, now, offset (the viewer's minutes from UTC), heldAt (when the answer
-- was received). Each section is nil when the answer does not carry it.
function Model.Card(answer, opts)
	opts = opts or {}
	local p = type(answer) == "table" and answer.p or nil
	if type(p) ~= "table" then return nil end
	local card = { name = opts.name or "", faction = opts.faction, emb = p.emb, sub = p.sub, print = answer.h,
		logo = type(opts.logo) == "string" and opts.logo or nil }   -- the custom logo's code (#401): drawn over `emb`
	-- identity line: languages and commitment
	if type(p.lang) == "number" and p.lang > 0 then
		local langs, names, ids = {}, {}, E().LanguagesOf(p.lang, opts.locale)
		for _, i in ipairs(ids) do
			langs[#langs + 1] = E().LanguageShort(i)
			names[#names + 1] = E().LanguageLabel(i)
		end
		if #ids > 0 then card.langs, card.langNames, card.langIds = concat(langs, " · "), concat(names, ", "), ids end
	end
	if p.pace then card.pace, card.paceTip = E().PaceLabel(p.pace), E().PaceTip(p.pace) end
	if p.first then card.listed = p.first end
	if p.upd then card.updated = p.upd end
	-- About
	if p.desc then card.about = { desc = p.desc } end
	-- Activity
	if p.tags or p.days or p.t0 then
		local a = { tags = {} }
		for i, id in ipairs(p.tags or {}) do a.tags[i] = E().ActivityLabel(id) end
		local days, from, to = Model.ToLocal(p.days, p.t0, p.t1, opts.offset)
		a.days = Model.DaysText(days)
		if p.t0 ~= nil and p.t1 ~= nil then
			if p.t0 == p.t1 then
				a.time = tr("GPED_ALL_DAY")
			else
				a.time = Model.FormatMinutes(from) .. "–" .. Model.FormatMinutes(to)
				a.utc = ("%s–%s UTC"):format(Model.FormatMinutes(p.t0), Model.FormatMinutes(p.t1))
			end
		end
		card.activity = a
	end
	-- Looking for
	if p.rec ~= nil then
		local look = { status = E().RecruitingLabel(p.rec), open = p.rec ~= E().RECRUITING.CLOSED, classes = {},
			newb = p.newb == true, badge = Model.Badge(p.rec) }
		local ids = {}
		for id in pairs(p.want or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local roles = {}
			for _, bit in ipairs(E().RoleList(p.want[id])) do roles[#roles + 1] = { bit = bit, text = E().RoleLabel(bit) } end
			local c = E().CLASS_ROLES[id]
			look.classes[#look.classes + 1] = { id = id, file = c and c.key or nil,
				name = id == 0 and tr("GPED_ANY_CLASS") or (E().ClassLabel(id) or tostring(id)), roles = roles,
				specs = Model.SpecsFor(id, p.want[id]) }
		end
		card.looking = look
	end
	-- Requirements
	if p.minL or p.minI or p.note then
		card.requirements = { level = p.minL, itemLevel = p.minI and p.minI > 0 and p.minI or nil, note = p.note }
	end
	-- Members (the statistics travel beside the profile, only when the part is on and there are enough)
	if type(answer.st) == "table" then
		local st = answer.st
		local cls = {}
		for id, n in pairs(st.cls or {}) do cls[#cls + 1] = { id = id, n = n, name = E().ClassLabel(id) or tostring(id),
			file = E().CLASS_ROLES[id] and E().CLASS_ROLES[id].key or nil } end
		table.sort(cls, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
		card.members = { total = st.m, active = st.a7, uniqueLo = st.u7lo, uniqueHi = st.u7hi, max = st.max, classes = cls }
	end
	-- Raid progress (#399) and the activity numbers (#400): beside the profile, only when their part is on
	if (type(answer.rp) == "string" or type(answer.rp) == "table") and ns.RaidProgress then
		local rows, newest = ns.RaidProgress.Rows(answer.rp)
		card.raids = { rows = rows, newest = newest, most = ns.RaidProgress.MostMembers(answer.rp) }
	end
	if type(answer.gs) == "table" then
		local gs = answer.gs
		card.numbers = { week = gs.w, total = gs.t, sources = gs.n, since = gs.s }
	end
	-- Contact
	if p.disc then card.contact = { link = Model.DiscordLink(p.disc) } end
	return card
end

-- "3 minutes ago", "2 days ago", "just now" (coarse ages of the panel).
function Model.AgeText(seconds)
	seconds = max(0, floor(tonumber(seconds) or 0))
	if seconds < 60 then return tr("GPED_AGE_NOW") end
	if seconds < 3600 then return tr("GPED_AGE_MIN"):format(floor(seconds / 60)) end
	if seconds < 86400 then return tr("GPED_AGE_HOURS"):format(floor(seconds / 3600)) end
	return tr("GPED_AGE_DAYS"):format(floor(seconds / 86400))
end

-- "2026-12-01" (UTC) for a time of the profile.
function Model.DayText(t)
	if type(t) ~= "number" or type(date) ~= "function" then return "" end
	return date("!%Y-%m-%d", t)
end

---------------------------------------------------------------------------------------------------------------------
-- Demo (SPEC-25 §13): the profile the Officers page shows in the demo mode; nothing is ever written
---------------------------------------------------------------------------------------------------------------------
function Model.DemoFields()
	return { sub = tr("GPED_DEMO_SUB"), emb = { t = 2, e = 1002, b = 2, gc = 0x1F3A58, bc = 0xE3B43D, ec = 0xF1ECE0 },
		desc = tr("GPED_DEMO_DESC"), lang1 = 1, lang = 1 + 16, pace = 2, tags = { 1, 2, 11 }, days = 1 + 4 + 16,
		t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [8] = 8, [11] = 1 + 2 }, newb = true, minL = 10,
		note = tr("GPED_DEMO_NOTE"), pub = GP().DEFAULT_PUB + 64 }
end

-- The demo's raid progress and numbers (#399, #400; shown only in the demo's preview): Molten Core cleared, Onyxia, two
-- bosses of Blackwing Lair.
Model.DEMO_RAIDS = { 610, 1060, 9, 611, 1062, 8, 663, 1030, 12, 664, 1030, 12, 665, 1031, 11, 666, 1031, 11, 667, 1037, 12,
	668, 1037, 12, 669, 1038, 12, 670, 1044, 10, 671, 1044, 10, 672, 1045, 12, 1084, 1040, 9 }
Model.DEMO_NUMBERS = { w = { 14, 6, 37, 212, 9 }, t = { 160, 41, 420, 5310, 88 }, n = 12, s = 1000 }

-- The demo's statistics (shown only in the demo's preview).
Model.DEMO_STATS = { m = 84, a7 = 31, u7lo = 18, u7hi = 24, max = 12, cls = { [1] = 5, [2] = 3, [5] = 6, [8] = 7, [11] = 10 } }

if ns.addon then ns.addon.ProfileEditorModel = Model end
