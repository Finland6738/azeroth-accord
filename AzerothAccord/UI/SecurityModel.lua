-- SecurityModel: what the Security views show, as plain data (M21.5; SPEC-26 §8, SPEC-10 Q203, Q204, Q216, ADR 0037). Lua 5.1.
--
-- The page, the Roster's column and the member card draw what this file returns; everything here is tested offline. The
-- score, the facts and the labels come from Data/SecurityScore.lua and are never computed again (SEC-01: Accord observes and
-- suggests, it never acts). Only an officer sees any of it (SEC-02) and only while the switch `security` is on.
--   Model.Allowed()               true for an officer while the switch is on
--   Model.Shape(res)              the icon of a light: a filled circle, a triangle, an octagon, an empty circle, a tick, a
--                                 crossed octagon. The shape changes with the light: the colour never stands alone (SEC-17)
--   Model.LightText(res, size)    the picture and the score, as an inline text ("<icon> 74"; no number for grey, cleared,
--                                 malicious)
--   Model.WordText(res)           the word of the light ("Unusual activity")
--   Model.Rows(filter, t)         the rows of the page: { guid, name, classFile, main, res, label, sortKey, former }
--   Model.Text(row, column)       the plain text of a cell of the page
--   Model.Tip(row)                the lines of a row's tooltip: the name, the facts (Data/SecurityScore.lua Facts)
--   Model.Observing(t)            true while the guild has not been observed long enough for a score (the empty state)
--   Model.Section(entry, open)    the section "Security" of the member card
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Model = {}
ns.SecurityModel, ns.modules = Model, ns.modules or {}
ns.modules.SecurityModel = Model

local L = ns.L
local type, ipairs, pairs, tostring = type, ipairs, pairs, tostring
local floor, sort = math.floor, table.sort

-- The shape of each light (SPEC-26 §5.3): the same picture is never two lights.
Model.SHAPES = { green = "fiber_manual_record", yellow = "warning", red = "report", grey = "radio_button_unchecked",
	cleared = "check", malicious = "dangerous" }
-- The colour token of each light (the shape and the word say it too); the colour modes change the tokens, not this table.
Model.TONES = { green = "ok", yellow = "warn", red = "err", grey = "text-3", cleared = "text-2", malicious = "err" }
-- The filter of the light, in the order of the chips (SPEC-26 §8.1). "red" also holds the Malicious ones.
Model.LIGHT_FILTERS = { "all", "red", "yellow", "green", "grey" }
Model.LIGHT_KEYS = { all = "SEC_FILTER_ALL", red = "SEC_LIGHT_RED", yellow = "SEC_LIGHT_YELLOW", green = "SEC_LIGHT_GREEN",
	grey = "SEC_LIGHT_GREY" }
Model.LABEL_FILTERS = { "any", "none", "suspected", "verified", "legit", "malicious" }
Model.DEFAULT_FILTER = { light = "all", label = "any", cleared = false, former = false, search = "" }

local function Score() return ns.SecurityScore end
local function now() return ns.Compat.ServerTime() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

-- true for an officer while the switch is on; false and why ("switch" | "officer") otherwise.
function Model.Allowed()
	if not (ns.Features and ns.Features.On("security")) then return false, "switch" end
	if not (ns.Role and ns.Role:IsOfficer()) then return false, "officer" end
	return Score() ~= nil
end

-- The prime band setting (M21.9, SEC-32): shown only to an officer while the format 2 switch is on.
function Model.BandVisible() return Model.Allowed() == true and ns.Security ~= nil and ns.Security.BandAllowed() == true end
function Model.BandHour(h) return ("%02d:00"):format(h) end
function Model.Band() return ns.Security.BAND[1], ns.Security.BAND[2] end

-- Sets the band from the two choices; returns true, or false and a text for the page.
function Model.SetBand(a, b)
	if not Model.BandVisible() then return false, "" end
	local ok, why = ns.Security:SetBand(a, b)
	if ok then return true end
	return false, why == "range" and ns.L["SEC_BAND_ERR"] or ""
end

function Model.Shape(res) return Model.SHAPES[res and res.light or "grey"] or Model.SHAPES.grey end

-- The inline picture of a light, tinted like the rest of the text; `size` points high.
function Model.Picture(res, size)
	local r, g, b = 1, 1, 1
	if ns.Theme then r, g, b = ns.Theme.Color(Model.TONES[res and res.light or "grey"] or "text-1") end
	return ns.Assets.IconText(Model.Shape(res), size or 14, res and res.light == "green", r, g, b)
end

function Model.WordText(res) return Score().Word(res) end

-- "<icon> 74" for a scored character; the picture alone for grey, cleared and malicious (the word is in the tooltip and on the page).
function Model.LightText(res, size)
	local picture = Model.Picture(res, size)
	if res and res.score and res.light ~= "cleared" and res.light ~= "malicious" then return picture .. " " .. res.score end
	return picture
end

-- The picture, the word and the score: the cell of the page and the first line of a tooltip.
function Model.FullText(res, size)
	local text = Model.Picture(res, size) .. " " .. Model.WordText(res)
	if res and res.score and res.light ~= "cleared" then text = text .. " · " .. res.score end
	return text
end

-- The key a column of lights sorts by: the score; Malicious above everything; grey and cleared have none, so they go last
-- whatever the direction (and the grey ones are given before the cleared ones).
function Model.SortKey(res)
	if res.light == "malicious" then return 101 end
	if res.light == "cleared" or res.light == "grey" then return nil end
	return res.score
end

-- true while the guild's coverage in the window is under the 10 hours of SEC-17: the page then says it is still observing.
function Model.Observing(t)
	local S = Score()
	if not S then return true end
	local _, cov = S:Window("Player-0-0", t or now())
	return (cov or 0) < S.MIN_COVERAGE
end

---------------------------------------------------------------------------------------------------------------------
-- The page: rows
---------------------------------------------------------------------------------------------------------------------
local function matchesLight(res, want)
	if want == "all" then return true end
	if want == "red" then return res.light == "red" or res.light == "malicious" end
	return res.light == want
end

local function matchesLabel(res, want)
	if want == "any" then return true end
	if want == "none" then return res.label == nil end
	return res.label ~= nil and res.label.label == want
end

local function mainName(guid)
	local A = ns.Accounts
	local m = A and A.MainOf and A:MainOf(guid)
	if not m or m.guid == guid then return m and "" or "" end
	local R = ns.Roster
	local e = R and R.ByGUID and R:ByGUID(m.guid)
	return e and (e.short or e.name) or m.name or ""
end

-- The rows of the page: every character of the guild (and, with `former`, the characters that left with a label), with
-- the light, the score and the label of Data/SecurityScore.lua. filter = { light, label, cleared, former, search }.
-- Order: the score, the highest first; the grey ones, then the cleared ones, at the end.
function Model.Rows(filter, t)
	filter = filter or Model.DEFAULT_FILTER
	t = t or now()
	local S = Score()
	local out = {}
	if not (S and Model.Allowed()) then return out end
	local needle = filter.search and filter.search ~= "" and Fold(filter.search) or nil
	local seen = {}
	local function add(guid, name, classFile, former)
		if seen[guid] then return end
		seen[guid] = true
		local res = S:Of(guid, t)
		if res.light == "cleared" and not filter.cleared then return end
		if not (matchesLight(res, filter.light or "all") and matchesLabel(res, filter.label or "any")) then return end
		if needle and not Fold(tostring(name)):find(needle, 1, true) then return end
		out[#out + 1] = { guid = guid, name = name, classFile = classFile, main = former and "" or mainName(guid), res = res,
			label = res.label, sortKey = Model.SortKey(res), former = former or nil }
	end
	for _, e in ipairs(ns.Roster and ns.Roster:Members() or {}) do
		if e.guid and not e.notInGuild then add(e.guid, e.short or e.name or "?", e.classFile) end
	end
	if filter.former then
		local S2 = ns.Store
		for guid, rec in pairs(S2 and S2:Records("seclabel") or {}) do
			if rec.l ~= "" then add(guid, L["SEC_FORMER_MEMBER"], nil, true) end
		end
	end
	local function rank(r)   -- scored first (high to low), then grey, then cleared
		if r.res.light == "cleared" then return 2 end
		if r.res.light == "grey" then return 1 end
		return 0
	end
	sort(out, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then return ra < rb end
		local ka, kb = a.sortKey or 0, b.sortKey or 0
		if ka ~= kb then return ka > kb end
		return ns.Normalize.Less(tostring(a.name), tostring(b.name))
	end)
	return out
end

local function duration(minutes)
	local s = floor(minutes * 60 + 0.5)
	return L["SEC_DURATION"]:format(floor(s / 60), s % 60)
end

-- The main facts of the window in one line: logins and average length, levels per online hour, the share in a capital, chat.
function Model.FactsLine(res)
	local w, p = res.window, res.parts
	if not (w and p) or (p.sessions or 0) == 0 then return "" end
	local parts = { L["SEC_ROW_LOGINS"]:format(p.sessions, duration(w.m / p.sessions)) }
	if w.m > 0 then
		local lph = ns.Security.LevelsPerHour(w.l0, w.l1, w.m)
		if lph and not p.atTop then parts[#parts + 1] = L["SEC_ROW_LEVELS"]:format(lph) end
		parts[#parts + 1] = L["SEC_ROW_CAPITAL"]:format(floor(100 * w.zc / w.m + 0.5))
	end
	parts[#parts + 1] = L["SEC_ROW_CHAT"]:format(w.g)
	-- the score v2 tells a signal that could not be computed from one that is 0 (SPEC-26 §5.1)
	if p.naCount and p.naCount > 0 then parts[#parts + 1] = L["SEC_ROW_NA"]:format(p.naCount) end
	return table.concat(parts, " · ")
end

function Model.LabelText(label)
	if not label then return "" end
	return L[ns.SecurityScore.LABELS[label.label]]
end

-- The plain text of a cell of the page.
function Model.Text(row, column)
	if column == "name" then return escape(row.name) end
	if column == "main" then return escape(row.main or "") end
	if column == "light" then return Model.FullText(row.res) end
	if column == "facts" then return Model.FactsLine(row.res) end
	if column == "label" then return Model.LabelText(row.label) end
	if column == "coverage" then
		local m = row.res.window and row.res.window.m or 0
		return m > 0 and L["SEC_ROW_MINUTES"]:format(floor(m + 0.5)) or ""
	end
	return ""
end

-- The tooltip of a row (and of the roster's cell): the name, then the facts; every line is escaped.
function Model.Tip(guid, name, t)
	local S = Score()
	if not (S and Model.Allowed() and type(guid) == "string") then return nil end
	local lines = { escape(name or "?") }
	for _, line in ipairs(S:Facts(guid, t or now())) do lines[#lines + 1] = line end
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- The roster's column
---------------------------------------------------------------------------------------------------------------------
-- The text of the cell and its tone hint; "" for a member and while the switch is off.
function Model.Cell(entry, t)
	if not (type(entry) == "table" and type(entry.guid) == "string" and not entry.notInGuild and Model.Allowed()) then return "" end
	local res = Score():Of(entry.guid, t or now())
	return Model.LightText(res), res.light == "grey" and "muted" or nil
end

function Model.Sort(entry, t)
	if not (type(entry) == "table" and type(entry.guid) == "string" and not entry.notInGuild and Model.Allowed()) then return nil end
	return Model.SortKey(Score():Of(entry.guid, t or now()))
end

---------------------------------------------------------------------------------------------------------------------
-- Labels
---------------------------------------------------------------------------------------------------------------------
Model.ERRORS = { officer = "SEC_ERR_OFFICER", demo = "SEC_ERR_DEMO", off = "SEC_ERR_OFF", guid = "SEC_ERR_GUID",
	label = "SEC_ERR_LABEL", reason = "SEC_ERR_REASON", none = "SEC_ERR_NONE" }

function Model.ErrorText(why) return L[Model.ERRORS[why] or "SEC_ERR_OFF"] end

-- Sets (label ~= "" and not nil) or removes the label of `guid`; returns true, or false and a reason key.
function Model.Apply(guid, label, reason)
	local S = Score()
	if not (S and Model.Allowed()) then return false, "officer" end
	local rec, why
	if label == nil or label == "" then rec, why = S:ClearLabel(guid) else rec, why = S:SetLabel(guid, label, reason) end
	if not rec then return false, why end
	return true, rec
end

-- "Remove label" of the card: "press, then Confirm". Returns "armed", or what Apply returns.
function Model.CardRemove(guid)
	local ok, why = "armed", nil
	if ns.Widgets.Confirmed(Model, guid) then ok, why = Model.Apply(guid, "") end
	if ns.MemberCard then ns.MemberCard:Refresh() end
	return ok, why
end

---------------------------------------------------------------------------------------------------------------------
-- The member card
---------------------------------------------------------------------------------------------------------------------
-- The section "Security" of the card (SPEC-26 §8.3): everything of the tooltip, then the labels of the account's other
-- characters, then the commands. `open(guid, name)` opens the label dialog.
function Model.Section(entry, open)
	if not (type(entry) == "table" and type(entry.guid) == "string" and not entry.notInGuild and Model.Allowed()) then return nil end
	local S = Score()
	local res = S:Of(entry.guid, now())
	local lines = { { text = Model.FullText(res) } }
	local facts = S:Facts(res, now())
	for i = 2, #facts do lines[#lines + 1] = { text = facts[i], muted = true } end
	local A = ns.Accounts
	local g = A and A.GroupOf and A:GroupOf(entry.guid)
	for _, m in ipairs(g and g.members or {}) do
		local label = m.guid ~= entry.guid and S:Label(m.guid)
		if label then
			lines[#lines + 1] = { text = L["SEC_CARD_OTHER"]:format(escape(m.name or "?"), Model.LabelText(label)), muted = true }
		end
	end
	if S:CanLabel() then
		local name = entry.short or entry.name or "?"
		lines[#lines + 1] = { text = L["SEC_SET_LABEL"], action = true, button = true, icon = "edit",
			onClick = function() if open then open(entry.guid, name) end end }
		if res.label then
			local armed = ns.Widgets.IsArmed(Model, entry.guid)
			lines[#lines + 1] = { text = L[armed and "CONFIRM_BUTTON" or "SEC_CLEAR_LABEL"], action = true, button = true,
				icon = "delete", onClick = function() Model.CardRemove(entry.guid) end }
		end
	end
	return { id = "security", title = L["SEC_CARD_TITLE"], lines = lines }
end

if ns.addon then ns.addon.SecurityModel = Model end
