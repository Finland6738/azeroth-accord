-- GroupsModel: what the Groups view shows and does, without a frame (SPEC-13 §6.10, M9.7). Lua 5.1, tested offline.
--
--   List        Model.Filter / ToggleKind / SetFits / ToggleRole / SetActivity / SetSearch, KindChips, RoleChoices,
--               FitsTip, ActivityChoices, Rows, Text, Detail(id, t), Apply, Withdraw
--   Post        Model.ActivityList(kind), Defaults(kind, act), Values(rec), ReadForm(values), Submit(values, confirmed),
--               Update(values), Close()
--   My group    Model.Own(), ApplicantRows(), ApplicantText, ApplicantCount(), Accept(name), Decline(name)
--   M18 finder  (switch `groupfinder`, SPEC-22 §7) Slots(rec), SlotsWords(rec), RowAction(row, t), Blocked(row, t),
--               RequestChoice(id), Request(id, role, message), Cancel(id), Meta(row, t, withAge), FinderTip(row, t),
--               Empty(rows), ShowAll()
--   Game finder Model.GameButton(), GameList(), GameRemove() (M9.8, Data/GameFinder.lua): only from the leader's click
-- Every action answers `true, text` or `false, text`: the text is what the view says under its buttons. Nothing here
-- sends or writes by itself: Data/Groups.lua does, and checks everything again.
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.GroupsModel, ns.modules = Model, ns.modules or {}
ns.modules.GroupsModel = Model

local L = ns.L
local type, ipairs, pairs, tostring, tonumber, next = type, ipairs, pairs, tostring, tonumber, next
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local sort, concat = table.sort, table.concat

Model.KIND_ICON = { dungeon = "skull", raid = "dragon", quest = "book", elite = "star", pvp = "sword", farm = "bag",
	prof = "construction", help = "info", other = "flag" }
Model.FITS_ICON = "person_check"
Model.DURATIONS = { 1800, 3600, 7200, 14400 }

-- What is not saved: the activity chosen and the text of the search box.
Model.session = { act = "", search = "" }

local function G() return ns.Groups end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function lower(s) return type(s) == "string" and ns.Normalize.Fold(s) or "" end   -- Cyrillic and accents too (L10N-04)
local function escape(s) return ns.Contacts and ns.Contacts.Escape(s) or (tostring(s):gsub("|", "||")) end
local function instance(kind) return kind == "dungeon" or kind == "raid" end
-- The click that may have closed the guild listing also removes its private listing in the game's finder (LFG-05).
local function gameClose() if ns.GameFinder then ns.GameFinder:CloseWith() end end

function Model.KindText(kind) return L["GRP_KIND_" .. tostring(kind):upper()] end
function Model.RoleText(role) return L["GRP_ROLE_" .. tostring(role):upper()] end
-- The role's name with its icon before it.
function Model.RoleLabel(role)
	local text = Model.RoleText(role)
	return ns.Assets and ns.Assets.RoleLabel(role, text, 14) or text
end

-- Several roles in words (issue #382): "Tank / Healer"; with `labels`, each with its icon.
function Model.RolesNames(roles, labels)
	local out = {}
	for i, r in ipairs(G().RoleList(roles)) do out[i] = labels and Model.RoleLabel(r) or Model.RoleText(r) end
	return concat(out, " / ")
end

-- The roles of an application: its rs, else its r.
local function appRoles(app)
	local list = G().RoleList(app and app.rs)
	if #list == 0 and app then list = G().RoleList({ app.r }) end
	return list
end
Model.AppRoles = appRoles

-- The icons of the Groups pages are filled (ui-style §9.10) and in the colour of the text.
local function icon(name)
	return ns.Assets and ns.Assets.SurfaceIconText(name, 14) or ""
end

local function roleIcon(role)
	return ns.Assets and ns.Assets.RoleText(role, 14) or ""
end

-- The roles still wanted as icons with a number: "[tank]1 [healer]1 [damage]2".
function Model.RolesText(need)
	local out = {}
	for _, r in ipairs(G().ROLES) do
		local n = need and need[r] or 0
		if n > 0 then out[#out + 1] = roleIcon(r) .. n end
	end
	return concat(out, "  ")
end

-- The same in words, each with its icon: "[tank] Tank 1, [healer] Healer 1".
function Model.RolesWords(need)
	local out = {}
	for _, r in ipairs(G().ROLES) do
		local n = need and need[r] or 0
		if n > 0 then out[#out + 1] = Model.RoleLabel(r) .. " " .. n end
	end
	return concat(out, ", ")
end

function Model.LevelsText(rec)
	if rec.min == rec.max then return tostring(rec.min) end
	return rec.min .. "-" .. rec.max
end

-- "45 min", "1 h 20 min": the time left, rounded up to the minute.
function Model.LeftText(seconds)
	local m = floor((max(0, seconds) + 59) / 60)
	if m < 60 then return L["GRP_MINUTES"]:format(m) end
	return L["GRP_HOURS"]:format(floor(m / 60), m % 60)
end

local ERRORS = { off = true, kind = true, act = true, level = true, size = true, need = true, have = true, duration = true,
	invalid = true, rev = true, missing = true, status = true, own = true, offline = true, role = true, wait = true,
	limit = true, applicant = true, leader = true, full = true, raid = true, invite = true, mylevel = true, blocked = true }

-- A refusal of the game (issue #455) is also said in chat: the view's line may be off screen when the click came from a
-- notice.
function Model.SayRefused(why)
	if why == "blocked" and ns.addon then ns.addon:Print(L["GRP_ERR_BLOCKED"]) end
end

function Model.ErrorText(why)
	if ERRORS[why] then return L["GRP_ERR_" .. why:upper()] end
	return L["GRP_ERR_OTHER"]:format(tostring(why))
end

---------------------------------------------------------------------------------------------------------------------
-- The list and its filters
---------------------------------------------------------------------------------------------------------------------
function Model.Filter()
	local f = G():Filter()
	f.act, f.search = Model.session.act, Model.session.search
	return f
end

local function save(change)
	local f = G():Filter()
	change(f)
	G():SetFilter(f)
	return f
end

-- A kind chip: "all" clears the choice, another one is added or taken away.
function Model.ToggleKind(kind)
	return save(function(f)
		if kind == "all" then f.kinds = {} else f.kinds[kind] = (not f.kinds[kind]) or nil end
	end)
end

function Model.SetFits(on) return save(function(f) f.fits = on and true or false end) end
function Model.ToggleRole(role)
	return save(function(f)
		f.chosen = true
		f.roles[role] = (not f.roles[role]) or nil
	end)
end
function Model.SetActivity(id) Model.session.act = id or "" end
function Model.SetSearch(text) Model.session.search = lower(text) end

function Model.ResetSession() Model.session.act, Model.session.search = "", "" end

-- The kinds that have a filter (Groups.FILTER_KINDS), each with its icon. Issue #382 (owner): no All any more, nothing
-- ticked shows everything.
function Model.KindChips()
	local f = G():Filter()
	local out = {}
	for _, kind in ipairs(G().FILTER_KINDS) do
		out[#out + 1] = { id = kind, text = Model.KindText(kind), icon = Model.KIND_ICON[kind], on = f.kinds[kind] == true }
	end
	return out
end

-- The role buttons: tank, healer and damage, whatever the class (the saved filters are the account's, and a player may
-- look for a group that needs a role their character cannot take). `tip` are the lines of the button's tooltip.
function Model.RoleChoices()
	local f = G():Filter()
	local out = {}
	for _, r in ipairs(G().ROLES) do
		local tip = (G().FinderOn() and "GRPF_ROLE_TIP_" or "GRP_ROLE_TIP_") .. r:upper()
		out[#out + 1] = { id = r, text = Model.RoleText(r), icon = ns.Assets.RoleIcon(r), on = f.roles[r] == true,
			hue = { ns.Assets.RoleColor(r) }, tip = { Model.RoleText(r), L[tip] } }
	end
	return out
end

function Model.FitsTip() return { L["GRP_FITS"], L["GRP_FITS_TIP"] } end

local function activityID(rec) return rec.kind .. ":" .. tostring(rec.act) end

-- "All activities" and one choice per activity among the listings held.
function Model.ActivityChoices()
	local seen, out = {}, {}
	for _, e in ipairs(G():List()) do
		local id = activityID(e.rec)
		if not seen[id] then
			seen[id] = true
			out[#out + 1] = { id = id, text = escape(G().ActivityName(e.rec)) }
		end
	end
	if Model.session.act ~= "" and not seen[Model.session.act] then Model.session.act = "" end
	sort(out, function(a, b)
		if a.text ~= b.text then return a.text < b.text end
		return a.id < b.id
	end)
	table.insert(out, 1, { id = "", text = L["GRP_ACT_ALL"] })
	return out
end

local function leaderName(guid)
	if guid == compat().Player.GUID() then return compat().Player.FullName() or "?" end
	return G().ShortName(guid)
end

local function describe(rec, status)
	local me = compat().Player.GUID()
	return { id = rec.id, rec = rec, status = status, name = G().ActivityName(rec), leader = leaderName(rec.author),
		mine = rec.author == me, app = G():Mine(rec.id) }
end

-- Whether a row passes the filters (`level`: the player's). The role filter keeps the listings that still need one of
-- the roles chosen; the search looks at the activity, the leader, the note and the meeting point. With the M18 finder
-- (SPEC-22 §7.2) the roles keep the open listings with a free slot for one of them (Flex: any role while there is
-- room), and the player's own listing and the ones asked to join pass the level and the roles.
function Model.Matches(row, f, level)
	local rec = row.rec
	if next(f.kinds) and not f.kinds[rec.kind] then return false end
	if f.act and f.act ~= "" and activityID(rec) ~= f.act then return false end
	local finder = G().FinderOn()
	local kept = row.mine or (finder and row.app ~= nil)
	if f.fits and level and not kept and not G().LevelFits(rec, level) then return false end
	if next(f.roles) and not (finder and kept) then
		if finder and row.status ~= "open" then return false end
		local wanted = false
		for r in pairs(f.roles) do
			if finder and G().HasSlot(rec, r) or not finder and (rec.need[r] or 0) > 0 then wanted = true end
		end
		if not wanted then return false end
	end
	if f.search and f.search ~= "" then
		local hay = lower(concat({ row.name, row.leader, rec.note or "", rec.meet or "" }, "\n"))
		if not hay:find(f.search, 1, true) then return false end
	end
	return true
end

-- The listings of the table, the newest first.
function Model.Rows()
	local f, level = Model.Filter(), compat().Player.Level()
	local out = {}
	for _, e in ipairs(G():List()) do
		local row = describe(e.rec, e.status)
		if Model.Matches(row, f, level) then out[#out + 1] = row end
	end
	return out
end

-- The state of the player's application to a listing, or nil.
function Model.AppText(app)
	if not app then return nil end
	if app.state == "waiting" then return L["GRP_APP_WAITING"]:format(Model.RolesNames(appRoles(app), true)) end
	if app.state == "accepted" then return L["GRP_APP_ACCEPTED"] end
	if app.state == "declined" then return L["GRP_APP_DECLINED"] end
	return L["GRP_APP_CLOSED"]
end

function Model.StatusText(row)
	local app = Model.AppText(row.app)
	if app then return app end
	if row.status ~= "open" then return L["GRP_STATUS_" .. row.status:upper()] end
	return row.mine and L["GRP_YOURS"] or ""
end

function Model.Text(row, column, t)
	local rec = row.rec
	if column == "kind" then return icon(Model.KIND_ICON[rec.kind]) .. " " .. Model.KindText(rec.kind) end
	if column == "activity" then return escape(row.name) end
	if column == "levels" then return Model.LevelsText(rec) end
	if column == "roles" then return row.status == "open" and Model.RolesText(rec.need) or "" end
	if column == "size" then return rec.have .. "/" .. rec.size end
	if column == "leader" then return escape(row.leader) end
	if column == "age" then return ns.Provenance.AgeText(max(0, (t or now()) - rec.created)) end
	if column == "left" then return row.status == "open" and Model.LeftText(rec.ends - (t or now())) or "" end
	if column == "state" then return Model.StatusText(row) end
	return ""
end

-- The lines of a row's tooltip.
function Model.TipLines(row, t)
	local rec = row.rec
	local tip = { escape(row.name), { text = Model.KindText(rec.kind) .. " - " .. Model.LevelsText(rec), token = "text-3" } }
	if row.status == "open" then tip[#tip + 1] = L["GRP_NEEDS"]:format(Model.RolesWords(rec.need)) end
	if rec.note then tip[#tip + 1] = escape(rec.note) end
	if rec.meet then tip[#tip + 1] = L["GRP_MEET_LINE"]:format(escape(rec.meet)) end
	tip[#tip + 1] = { text = L["GRP_LED_BY"]:format(escape(row.leader), Model.Text(row, "age", t)), token = "text-3" }
	local state = Model.StatusText(row)
	if state ~= "" then tip[#tip + 1] = { text = state, token = "accent-text" } end
	return tip
end

-- The panel under the table for one listing: nil when it is gone, else { row, title, info, note, state, own, roles =
-- { { id, text } } (the needed ones), preselect, canApply, canWithdraw, hint (why Apply is not offered) }.
function Model.Detail(id)
	local rec = id and G():Get(id)
	if not rec or G().Expired(rec, now()) or G().Delisted(rec) then return nil end
	local row = describe(rec, G():Status(rec))
	local d = { row = row, own = row.mine, roles = {}, canApply = false, canWithdraw = false }
	d.title = L["GRP_DETAIL_TITLE"]:format(escape(row.name), escape(row.leader))
	local info = { Model.KindText(rec.kind), L["GRP_LEVELS_LINE"]:format(Model.LevelsText(rec)), rec.have .. "/" .. rec.size }
	if row.status == "open" then info[#info + 1] = L["GRP_NEEDS"]:format(Model.RolesWords(rec.need)) end
	d.info = concat(info, " - ")
	local note = {}
	if rec.note then note[#note + 1] = escape(rec.note) end
	if rec.meet then note[#note + 1] = L["GRP_MEET_LINE"]:format(escape(rec.meet)) end
	d.note = concat(note, " - ")
	d.state = Model.StatusText(row)
	d.canWithdraw = row.app ~= nil and row.app.state == "waiting"
	if row.mine or d.canWithdraw or row.status ~= "open" or (row.app and row.app.state == "accepted") then return d end
	if ns.Store:SameAccount(compat().Player.GUID(), rec.author) then
		d.hint = L["GRP_ERR_OWN"]
	elseif not G().LevelFits(rec, compat().Player.Level()) then
		d.hint = L["GRP_ERR_MYLEVEL"]
	else
		for _, r in ipairs(G().ROLES) do
			if (rec.need[r] or 0) > 0 then d.roles[#d.roles + 1] = { id = r, text = Model.RoleLabel(r) } end
		end
		d.preselect = G().PreferredRole(rec)
		d.canApply = #d.roles > 0
	end
	return d
end

function Model.Apply(id, role, comment)
	if not role then return false, L["GRP_PICK_ROLE"] end
	local ok, why = G():Apply(id, role, comment)
	if ok then return true, L["GRP_APPLIED"] end
	return false, Model.ErrorText(why == "level" and "mylevel" or why)
end

function Model.Withdraw(id)
	local ok, why = G():Withdraw(id)
	if ok then return true, L["GRP_WITHDRAWN"] end
	return false, Model.ErrorText(why)
end

---------------------------------------------------------------------------------------------------------------------
-- The M18 finder: the list of the split page (SPEC-22 §7.3-§7.5, §7.8)
---------------------------------------------------------------------------------------------------------------------
Model.ASKING = 5   -- seconds the empty list says it is asking the guild (GASK)

function Model.StyleText(ps) return ps and L["GRPF_STYLE_" .. tostring(ps):upper()] or nil end

-- The places taken of each role in a listing of a template size written by M18: the template less what is wanted,
-- made to add up to `have` (the leader's role holds at least the leader).
local function taken(rec)
	local tpl, out, sum = G().TemplateFor(rec.kind, rec.size), {}, 0
	for _, r in ipairs(G().ROLES) do
		out[r] = max(0, (tpl[r] or 0) - (rec.need[r] or 0))
		if r == rec.lr then out[r] = max(out[r], 1) end
		sum = sum + out[r]
	end
	for _, r in ipairs({ "d", "h", "t" }) do
		local cut = min(sum - rec.have, out[r] - (r == rec.lr and 1 or 0))
		if cut > 0 then out[r], sum = out[r] - cut, sum - cut end
	end
	if sum < rec.have then out.d = out.d + rec.have - sum end
	return out
end

-- The places of a listing: { kind, count = "2/5", groups = { { role?, taken, free } } }. kind "icons" (5 and 10: a
-- picture per place), "counts" (20 and 40: a picture and a number per role), "need" (a listing of M9 whose places are
-- not known by role at 20 or 40, or whose size has no template: the roles wanted), "flex" (the count only). A listing of
-- M9 (no `lr`) shows the places taken without a role (a group without `role`).
function Model.Slots(rec)
	local out = { count = rec.have .. "/" .. rec.size, groups = {} }
	if rec.fx then
		out.kind = "flex"
		return out
	end
	local template = G().TEMPLATES[rec.size] ~= nil
	local known = template and rec.lr ~= nil
	if known then
		out.kind = rec.size >= 20 and "counts" or "icons"
	else
		out.kind = (template and rec.size < 20) and "icons" or "need"
		if out.kind == "icons" then out.groups[1] = { taken = rec.have, free = 0 } end
	end
	local by = known and taken(rec) or {}
	for _, r in ipairs(G().ROLES) do
		local n, free = by[r] or 0, rec.need[r] or 0
		if n + free > 0 then out.groups[#out.groups + 1] = { role = r, taken = n, free = free } end
	end
	return out
end

-- The same in words, for the tooltip.
function Model.SlotsWords(rec)
	local s = Model.Slots(rec)
	if s.kind == "flex" then return s.count .. " - " .. L["GRPF_ANY_ROLE"] end
	local parts = { s.count }
	for _, g in ipairs(s.groups) do
		if not g.role then
			parts[#parts + 1] = L["GRPF_UNKNOWN_ROLE"]:format(g.taken)
		elseif rec.lr and s.kind ~= "need" then
			parts[#parts + 1] = L["GRPF_SLOT"]:format(Model.RoleText(g.role), g.taken, g.taken + g.free)
		elseif g.free > 0 then
			parts[#parts + 1] = L["GRPF_WANTED"]:format(Model.RoleText(g.role), g.free)
		end
	end
	return concat(parts, ", ")
end

-- The roles the player may ask this listing for: the class can take them and there is a free slot.
function Model.RequestRoles(rec)
	local out = {}
	local class = compat().Player.ClassFile()
	for _, r in ipairs(G().ROLES) do
		if G().CanTake(class, r) and G().HasSlot(rec, r) then out[#out + 1] = r end
	end
	return out
end

-- The whole minutes before the player may ask a listing that declined it again; nil when it may.
function Model.WaitMinutes(app, t)
	if not app or app.state ~= "declined" then return nil end
	local left = G().DECLINE_WAIT - ((t or now()) - (app.at or 0))
	if left <= 0 then return nil end
	return ceil(left / 60)
end

-- Issue #549: the warning that a dungeon gives no experience: the player's own when its level is too high, else the one
-- for the levels up to `top` (a listing's max); nil when everyone up to `top` still gets experience.
function Model.NoXPText(kind, act, top)
	local from = G().NoXPFrom(kind, act)
	if not from then return nil end
	if G().NoXP(kind, act, compat().Player.Level()) then return L["GRPF_NOXP_YOU"] end
	if top and top >= from then return L["GRPF_NOXP_FROM"]:format(from) end
	return nil
end

-- Why Request to join is off on this row, as a sentence; nil when it is on (SPEC-22 §7.5).
function Model.Blocked(row, t)
	local rec = row.rec
	if ns.Store:SameAccount(compat().Player.GUID(), rec.author) then return L["GRP_ERR_OWN"] end
	if row.status == "offline" then return L["GRP_ERR_OFFLINE"] end
	if not G().LevelFits(rec, compat().Player.Level()) then return L["GRPF_OUT_OF_BAND"]:format(Model.LevelsText(rec)) end
	if #Model.RequestRoles(rec) == 0 then return L["GRPF_NO_SLOT"] end
	local minutes = Model.WaitMinutes(row.app, t)
	if minutes then return L["GRPF_WAIT"]:format(minutes) end
	if G():Waiting() >= G().MAX_MINE then return L["GRPF_ERR_LIMIT"] end
	return nil
end

-- What a row offers and says: { action = "request" | "withdraw" | nil, enabled, reason (why it is off), line (the
-- state in words, "" when there is nothing to say), token (its colour), tag (the word in place of a button) }.
function Model.RowAction(row, t)
	local app, rec = row.app, row.rec
	if app and app.state == "waiting" then
		return { action = "withdraw", enabled = true, token = "accent-text",
			line = L["GRPF_STATE_WAITING"]:format(Model.RolesNames(appRoles(app))) }
	end
	if app and app.state == "accepted" then
		-- issue #382: a request of several roles says which one the leader took
		local line = app.as and L["GRPF_ACCEPTED_AS"]:format(Model.RoleText(app.as)) or L["GRP_APP_ACCEPTED"]
		return { tag = L["GRPF_ACCEPTED_SHORT"], line = line, token = "accent-text" }
	end
	local out = { line = "", token = "text-2" }
	if row.mine then
		out.line, out.token = L["GRP_YOURS"], "accent-text"
	elseif app and app.state == "declined" then
		local minutes = Model.WaitMinutes(app, t)
		out.line = minutes and L["GRPF_STATE_WAIT"]:format(minutes) or L["GRP_APP_DECLINED"]
		out.token = "warn"
	elseif app then
		out.line = L["GRP_APP_CLOSED"]
	end
	local offline = row.status == "offline" and rec.status == "open"
	if out.line == "" and row.status ~= "open" then out.line = L["GRP_STATUS_" .. row.status:upper()] end
	if row.status ~= "open" and not offline then return out end
	out.action = "request"
	out.reason = Model.Blocked(row, t)
	out.enabled = out.reason == nil
	return out
end

-- The line after the leader's name: the age (when the table has no column for it) and the state.
function Model.Meta(row, t, withAge)
	local parts = {}
	if withAge then parts[#parts + 1] = Model.Text(row, "age", t) end
	local line = Model.RowAction(row, t).line
	if line ~= "" then parts[#parts + 1] = line end
	return concat(parts, " - ")
end

-- The box of Request to join: { id, title, roles = { role }, preselect, preselected = { role } }, or nil when the
-- listing takes no request. Issue #382: a request may ask for several roles; preselected are the roles toggled on top
-- that are offered, else the usual preference, else the first offered (`preselect`: the first of them).
function Model.RequestChoice(id)
	local rec = id and G():Get(id)
	if not rec then return nil end
	local row = describe(rec, G():Status(rec))
	local action = Model.RowAction(row)
	if action.action ~= "request" or not action.enabled then return nil, action.reason end
	local roles = Model.RequestRoles(rec)
	local offered = {}
	for _, r in ipairs(roles) do offered[r] = true end
	local on, picked = G():Filter().roles, {}
	for _, r in ipairs(roles) do
		if on[r] then picked[#picked + 1] = r end
	end
	local usual = G().PreferredRole(rec)
	if #picked == 0 and usual and offered[usual] then picked[1] = usual end
	if #picked == 0 then picked[1] = roles[1] end
	-- issue #549: a player too high for the dungeon may ask, and is told
	local noxp = G().NoXP(rec.kind, rec.act, compat().Player.Level()) and L["GRPF_NOXP_YOU"] or nil
	return { id = id, title = L["GRPF_ASK_TITLE"]:format(escape(row.name)), roles = roles,
		preselect = picked[1], preselected = picked, noxp = noxp }
end

local REQUEST_ERRORS = { level = "mylevel" }

-- `role`: one role, or a list of roles (issue #382).
function Model.Request(id, role, message)
	if not role or (type(role) == "table" and #G().RoleList(role) == 0) then return false, L["GRP_PICK_ROLE"] end
	local ok, why = G():Apply(id, role, message)
	if ok then return true, L["GRPF_REQUESTED"] end
	if why == "limit" then return false, L["GRPF_ERR_LIMIT"] end
	return false, Model.ErrorText(REQUEST_ERRORS[why] or why)
end

function Model.Cancel(id)
	local ok, why = G():Withdraw(id)
	if ok then return true, L["GRPF_WITHDRAWN"] end
	return false, Model.ErrorText(why)
end

local function className(file)
	for _, c in ipairs(file and compat().Classes() or {}) do
		if c.file == file then return c.name or "" end
	end
	return ""
end

local function who(entry, name)
	if not entry then return name end
	return L["GRPF_MEMBER"]:format(name, className(entry.classFile), entry.level or 0)
end

-- The other members of the leader's group, when this client is in it (a listing carries no member list).
local function members(rec)
	local list = compat().Group.Roles and compat().Group.Roles() or {}
	local there = rec.author == compat().Player.GUID()
	for _, m in ipairs(list) do
		if m.guid == rec.author then there = true end
	end
	if not there then return {} end
	local out = {}
	for _, m in ipairs(list) do
		local entry = ns.Roster and m.guid and ns.Roster:ByGUID(m.guid)
		out[#out + 1] = who(entry, escape(G().ShortName(m.guid, m.name)))
	end
	return out
end

-- The lines of a row's tooltip in the finder: everything the row cuts or does not show.
function Model.FinderTip(row, t)
	local rec = row.rec
	local tip = { escape(row.name), { text = Model.KindText(rec.kind) .. " - " .. Model.LevelsText(rec), token = "text-3" },
		Model.SlotsWords(rec) }
	local noxp = Model.NoXPText(rec.kind, rec.act, rec.max)
	if noxp then tip[#tip + 1] = { text = noxp, token = "warn" } end
	if rec.ps then tip[#tip + 1] = Model.StyleText(rec.ps) end
	if rec.note then tip[#tip + 1] = escape(rec.note) end
	if rec.meet then tip[#tip + 1] = L["GRP_MEET_LINE"]:format(escape(rec.meet)) end
	local entry = ns.Roster and ns.Roster:ByGUID(rec.author)
	tip[#tip + 1] = { text = L["GRP_LED_BY"]:format(who(entry, escape(row.leader)), Model.Text(row, "age", t)), token = "text-3" }
	local others = members(rec)
	if #others > 0 then
		tip[#tip + 1] = { text = L["GRPF_MEMBERS"], token = "text-3" }
		for _, line in ipairs(others) do tip[#tip + 1] = line end
	end
	local action = Model.RowAction(row, t)
	if action.line ~= "" then tip[#tip + 1] = { text = action.line, token = "accent-text" } end
	if row.app and row.app.msg then tip[#tip + 1] = L["GRPF_ANSWER"]:format(escape(row.app.msg)) end
	return tip
end

-- The seconds the page still waits for the guild's answers to GASK while it holds no listing, or nil (#556).
function Model.Asking()
	local asked = G().state.askedAt
	if not asked or #G():List() > 0 then return nil end
	local left = Model.ASKING - (compat().Now() - asked)
	return left > 0 and left or nil
end

-- Why the list is empty (SPEC-22 §7.8): nil with rows, else { text, showAll (offer to switch the filters off), asking }.
function Model.Empty(rows)
	if #rows > 0 then return nil end
	if #G():List() == 0 then
		if Model.Asking() then return { text = L["GRPF_ASKING"], asking = true } end
		return { text = ns.Widgets.CountedOnly(L["GRPF_EMPTY"]), create = true }
	end
	local f, level = Model.Filter(), compat().Player.Level()
	if f.fits then
		local bare, mine = { kinds = {}, roles = {}, fits = true }, false
		for _, e in ipairs(G():List()) do
			if Model.Matches(describe(e.rec, e.status), bare, level) then mine = true end
		end
		if not mine then return { text = L["GRPF_NO_LEVEL"] } end
	end
	return { text = L["GRPF_NO_MATCH"], showAll = true }
end

-- Show all: the kinds, the roles, the activity and the search go; Fits my level stays as it is.
function Model.ShowAll()
	Model.ResetSession()
	return save(function(f) f.kinds, f.roles, f.chosen = {}, {}, true end)
end

---------------------------------------------------------------------------------------------------------------------
-- The form
---------------------------------------------------------------------------------------------------------------------
-- The instances of a kind for the Select: the ones for the player's level first, then the others, each by level.
function Model.ActivityList(kind)
	local out, others = {}, {}
	if not (instance(kind) and ns.GroupActivities) then return out end
	local level = compat().Player.Level()
	for _, row in ipairs(ns.GroupActivities:List(kind)) do
		local text = L["GRP_ACT_CHOICE"]:format(escape(ns.GroupActivities:Name(row.mapID)), Model.LevelsText(row))
		local into = (level and level >= row.min and level <= row.max) and out or others
		into[#into + 1] = { id = row.mapID, text = text }
	end
	for _, c in ipairs(others) do out[#out + 1] = c end
	return out
end

-- The values a new listing of `kind` starts with (`act`: the instance, or nil), as the form holds them: texts.
function Model.Defaults(kind, act)
	local top = compat().Player.MaxLevel()
	local v = { kind = kind, act = "", min = "1", max = tostring(top), size = "5", have = "", t = "0", h = "0", d = "1",
		note = "", meet = "", duration = G().DURATION }
	if instance(kind) then
		local list = Model.ActivityList(kind)
		local id = act or (list[1] and list[1].id)
		local row = id and ns.GroupActivities:Get(id)
		v.act = row and id or nil
		if row then
			v.min, v.max = tostring(min(row.min, top)), tostring(min(row.max, top))
			v.size = tostring(row.size)
		end
		-- every free place of the instance, shared among the roles (the leader holds one)
		v.t, v.h, v.d = "1", "1", "2"
		if kind == "raid" and row then
			local healers = max(1, floor(row.size / 5))
			v.t, v.h, v.d = "2", tostring(healers), tostring(max(0, row.size - 3 - healers))
		end
	elseif kind == "help" then
		local state, zone = compat().Call("GetRealZoneText")
		v.act = state == compat().AVAILABLE and G().CleanText(zone, G().MAX_ACT) or ""
		v.size = "2"
	end
	return v
end

-- The values of the own listing, to change it.
function Model.Values(rec)
	return { kind = rec.kind, act = rec.act, min = tostring(rec.min), max = tostring(rec.max), size = tostring(rec.size),
		have = tostring(rec.have), t = tostring(rec.need.t or 0), h = tostring(rec.need.h or 0), d = tostring(rec.need.d or 0),
		note = rec.note or "", meet = rec.meet or "", duration = rec.ends - rec.created }
end

-- A whole number as typed: nil for an empty box, false for anything else that is not one.
function Model.Number(text)
	text = (tostring(text or ""):gsub("%s", ""))
	if text == "" then return nil end
	if not text:find("^%d%d?%d?%d?$") then return false end
	return tonumber(text)
end

-- The spec Groups:Post takes, from the values of the form; or nil and the field that is wrong.
function Model.ReadForm(v)
	local spec = { kind = v.kind, act = v.act, note = v.note, meet = v.meet, duration = v.duration, need = {} }
	for _, f in ipairs({ { "min", "level" }, { "max", "level" }, { "size", "size" }, { "have", "have" } }) do
		local n = Model.Number(v[f[1]])
		if n == false then return nil, f[2] end
		spec[f[1]] = n
	end
	for _, r in ipairs(G().ROLES) do
		local n = Model.Number(v[r])
		if n == false then return nil, "need" end
		spec.need[r] = n or 0
	end
	if instance(v.kind) then
		if type(v.act) ~= "number" then return nil, "act" end
	elseif v.kind ~= "help" and G().CleanText(v.act, G().MAX_ACT) == "" then
		return nil, "act"
	end
	return spec
end

-- The player's open listing, or nil.
function Model.Own()
	local me = compat().Player.GUID()
	for _, e in ipairs(G():List()) do
		if e.rec.author == me and e.status == "open" then return e.rec end
	end
	return nil
end

-- Post. With an open listing the first click only asks (`false, text, true`): the second one, `confirmed`, closes it
-- and posts the new one.
function Model.Submit(values, confirmed)
	local spec, bad = Model.ReadForm(values)
	if not spec then return false, Model.ErrorText(bad) end
	if Model.Own() and not confirmed then return false, L["GRP_CONFIRM_REPLACE"], true end
	local rec, why = G():Post(spec)
	gameClose()
	if not rec then return false, Model.ErrorText(why) end
	return true, L["GRP_POSTED"]
end

-- Update: the roles, the players already there, the levels, the note and the meeting point of the own listing. With
-- `original` (the values the form was filled with) only what the leader changed is sent, so an Accept made meanwhile,
-- also one still waiting to be written, is not undone.
function Model.Update(values, original)
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	local spec, bad = Model.ReadForm(values)
	if not spec then return false, Model.ErrorText(bad) end
	local function touched(key) return original == nil or values[key] ~= original[key] end
	local changes = {}
	if touched("t") or touched("h") or touched("d") then changes.need = spec.need end
	for _, key in ipairs({ "have", "min", "max", "note", "meet" }) do
		if touched(key) then changes[key] = spec[key] end
	end
	local ok, why = G():Update(own.id, changes)
	gameClose()
	if not ok then return false, Model.ErrorText(why) end
	return true, L["GRP_UPDATED"]
end

function Model.Close()
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	local rec, why = G():Close(own.id)
	gameClose()
	if not rec then return false, Model.ErrorText(why) end
	return true, L["GRP_CLOSED_DONE"]
end

---------------------------------------------------------------------------------------------------------------------
-- The game's Group Finder, privately (SPEC-13 §7, M9.8)
---------------------------------------------------------------------------------------------------------------------
-- The button of My group: { action = "GameList" | "GameRemove", text, tip = { lines } }, or nil when nothing is offered
-- (LFG-07: without the capability no button and no text).
function Model.GameButton()
	local GF = ns.GameFinder
	if not (GF and GF.Enabled()) then return nil end
	if GF:CanRemove() then
		return { action = "GameRemove", text = L["GRP_GAME_REMOVE"], enabled = not compat().InCombat(),
			tip = { L["GRP_GAME_REMOVE"], L["GRP_GAME_REMOVE_TIP"] } }
	end
	local own = Model.Own()
	if own and GF:Offer(own) then
		return { action = "GameList", text = L["GRP_GAME_LIST"], enabled = true,
			tip = { L["GRP_GAME_LIST"], L["GRP_GAME_TIP_PRIVATE"], L["GRP_GAME_TIP_FRIENDS"] } }
	end
	return nil
end

local function gameError(why)
	if why == "combat" then return L["GRP_GAME_ERR_COMBAT"] end
	return L["GRP_GAME_ERR"]:format(tostring(why))
end

-- The leader's click on "Also list in the game's finder" (LFG-02).
function Model.GameList()
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	local ok, why = ns.GameFinder:List(own.id)
	if not ok then return false, gameError(why) end
	return true, L["GRP_GAME_LISTED"]
end

-- The leader's click on "Remove from the game's finder".
function Model.GameRemove()
	local ok, why = ns.GameFinder:Remove()
	if not ok then return false, gameError(why) end
	return true, L["GRP_GAME_REMOVED"]
end

---------------------------------------------------------------------------------------------------------------------
-- The leader's applicants
---------------------------------------------------------------------------------------------------------------------
function Model.ApplicantRows()
	local own = Model.Own()
	if not own then return {} end
	local out = {}
	for _, a in ipairs(G():Applicants(own.id)) do
		local e = ns.Roster and a.guid and ns.Roster:ByGUID(a.guid)
		out[#out + 1] = { id = own.id, applicant = a.name, guid = a.guid, name = G().ShortName(a.guid, a.name), classFile = e and e.classFile,
			className = className(e and e.classFile), level = a.l or (e and e.level), role = a.r, comment = a.c, at = a.at }
	end
	return out
end

function Model.ApplicantCount()
	local own = Model.Own()
	return own and #G():Applicants(own.id) or 0
end

function Model.ApplicantText(a, column, t)
	if column == "name" then return escape(a.name) end
	if column == "class" then return a.className or "" end
	if column == "level" then return a.level and tostring(a.level) or "" end
	if column == "role" then return Model.RoleLabel(a.role) end
	if column == "comment" then return a.comment and escape(a.comment) or "" end
	if column == "age" then return ns.Provenance.AgeText(max(0, (t or now()) - a.at)) end
	return ""
end

-- Accept runs in the leader's click (GRP-07): Data/Groups.lua invites there.
function Model.Accept(name)
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	local ok, why = G():Accept(own.id, name)
	gameClose()
	if ok then return true, L["GRP_ACCEPTED_DONE"] end
	Model.SayRefused(why)
	return false, Model.ErrorText(why)
end

function Model.Decline(name)
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	local ok, why = G():Decline(own.id, name)
	if ok then return true, L["GRP_DECLINED_DONE"] end
	return false, Model.ErrorText(why)
end

if ns.addon then
	ns.addon.GroupsModel = Model
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Model.ResetSession() end) end
end
