-- GroupsCreateModel: what the right half of the M18 finder shows and does, without a frame (SPEC-22 §3.8, §4.5, §5,
-- §7.6, §7.7; M18.4). Lua 5.1, tested offline. It adds to ns.GroupsModel:
--
--   The form    Model.NewForm(draft), EditForm(rec), FormFromProposal(p), SetCategory, SetKind, SetAct, SetRole, SetSize,
--               StepFlex, SetLevel, ToggleStyle, MoveSlot, Spec(form), FormInfo(form), SubmitForm(form), CutBytes
--   My group    Model.OwnListing(dismissed), Summary(rec), Requests(rec), Answer(name, accept, message), Delist()
--   Proposal    Model.ProposalInfo(), DismissProposal(), WithdrawProposal()
-- A form is a plain table the view keeps: { category, kind, act, role, size (nil: the automatic one), fx, min, max (texts),
-- ps, note, game, editing (the listing's id), need (the slots the leader moved) }.
-- As in UI/GroupsModel.lua nothing here writes by itself: Data/Groups.lua does, and checks everything again. SubmitForm, Answer
-- and Delist run only in a click of the leader (the invitation of GRP-07 and the game's finder of LFG-02).
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = ns.GroupsModel
if not Model then return end

local L = ns.L
local type, ipairs, pairs, tostring, tonumber = type, ipairs, pairs, tostring, tonumber
local max, min = math.max, math.min
local concat, sort = table.concat, table.sort

local function G() return ns.Groups end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function escape(s) return ns.Contacts and ns.Contacts.Escape(s) or (tostring(s):gsub("|", "||")) end
local function instance(kind) return kind == "dungeon" or kind == "raid" end
local function activities() return ns.GroupActivities end
local function gameClose() if ns.GameFinder then ns.GameFinder:CloseWith() end end

local ERRORS = { leader = true, role = true, size = true, style = true, have = true, level = true, act = true,
	noaccord = true, leads = true }

local function errorText(why)
	if ERRORS[why] then return L["GRPC_ERR_" .. why:upper()] end
	return Model.ErrorText(why)
end

-- `text` cut to at most `limit` bytes, never inside a character; spaces stay (the player may still be typing).
function Model.CutBytes(text, limit)
	text = text or ""
	if #text <= limit then return text end
	local cut = max(0, limit)
	-- a byte 128..191 continues a character: step back to where it starts
	while cut > 0 do
		local nextByte = text:byte(cut + 1)
		if not nextByte or nextByte < 128 or nextByte >= 192 then break end
		cut = cut - 1
	end
	return text:sub(1, cut)
end

---------------------------------------------------------------------------------------------------------------------
-- The form
---------------------------------------------------------------------------------------------------------------------
-- The roles the class can take, as a set.
local function canTake()
	local out = {}
	for _, r in ipairs(G().ClassRoles()) do out[r] = true end
	return out
end

-- The role a new form starts with: the first toggled on top that the class takes, else the usual preference, else the
-- first of the class.
local function defaultRole()
	local can, on = canTake(), G():Filter().roles
	for _, r in ipairs(G().ROLES) do
		if can[r] and on[r] then return r end
	end
	local usual = G().PreferredRole({ need = { t = 1, h = 1, d = 1 } })
	if usual and can[usual] then return usual end
	return G().ClassRoles()[1]
end

local function band(form)
	local lo, hi = G().Band(form.kind, form.act)
	if not lo then lo, hi = G().Band("other", "") end
	return lo, hi
end

local function resetBand(form)
	local lo, hi = band(form)
	form.min, form.max = tostring(lo), tostring(hi)
end

-- A new activity: the automatic size again, its own levels, no slot moved.
local function resetSize(form)
	form.size, form.fx, form.need = nil, false, nil
end

local function zoneName()
	local state, zone = compat().Call("GetRealZoneText")
	return state == compat().AVAILABLE and G().CleanText(zone, G().MAX_ACT) or ""
end

-- The activity (an instance's mapID, or a text).
function Model.SetAct(form, act)
	if instance(form.kind) then
		if form.act == act then return end
		form.act = act
		resetSize(form)
		resetBand(form)
	else
		form.act = type(act) == "string" and act or ""
	end
end

function Model.SetKind(form, kind)
	if form.kind == kind then return end
	local was = form.kind
	form.kind = kind
	if instance(kind) then
		local list = Model.ActivityList(kind)
		form.act = list[1] and list[1].id or nil
	elseif kind == "help" then
		form.act = zoneName()
	elseif instance(was) or was == "help" or type(form.act) ~= "string" then
		form.act = ""
	end
	resetSize(form)
	resetBand(form)
end

function Model.SetCategory(form, category)
	if form.category == category then return end
	form.category = category
	-- Other starts with the kind of the same name, the first four are their own kind
	Model.SetKind(form, category == "other" and "other" or category)
end

-- A new form; `draft` (View:Compose, the Quests page): { kind, act }.
function Model.NewForm(draft)
	local form = { role = defaultRole(), note = "", game = false, fx = false }
	local kind = draft and draft.kind or "dungeon"
	form.category = activities().Category(kind)
	Model.SetKind(form, kind)
	if draft and draft.act and draft.act ~= "" then Model.SetAct(form, draft.act) end
	return form
end

-- The form of *Edit*: the own listing `rec` filled in (SPEC-22 §3.8).
function Model.EditForm(rec)
	local form = Model.NewForm({ kind = rec.kind, act = rec.act })
	form.editing, form.act = rec.id, rec.act
	form.role = rec.lr or form.role
	form.size, form.fx = rec.size, G().IsFlex(rec)
	form.min, form.max = tostring(rec.min), tostring(rec.max)
	form.ps, form.note = rec.ps, rec.note or ""
	return form
end

-- The form *Review* opens: what a member proposed (SPEC-22 §5). The role is the leader's own to choose.
function Model.FormFromProposal(p)
	local f = p.f
	local form = Model.NewForm({ kind = f.kind, act = f.act })
	if f.size or f.fx then form.size, form.fx = f.size, f.fx == true end
	if f.min then form.min = tostring(f.min) end
	if f.max then form.max = tostring(f.max) end
	form.ps, form.note = f.ps, f.note or ""
	return form
end

-- The size the form stands for: size, flex, the largest allowed, whether the activity is Flex only; nil for an instance
-- the table does not know.
local function effective(form)
	local auto, top, onlyFlex = G().AutoSize(form.kind, form.act)
	if not auto then return nil end
	local fx = form.fx == true or onlyFlex == true
	local size = form.size or auto
	if fx then size = max(G().MIN_SIZE, min(size, top)) end
	return size, fx, top, onlyFlex, auto
end

function Model.SetRole(form, role)
	if form.role ~= role then form.role, form.need = role, nil end
end

-- `size`: a number of Groups.SIZES, or "flex".
function Model.SetSize(form, size)
	local current, _, top = effective(form)
	if not current then return end
	form.need = nil
	if size == "flex" then
		form.fx, form.size = true, min(current, top)
	else
		form.fx, form.size = false, size
	end
end

function Model.StepFlex(form, delta)
	local size, fx, top = effective(form)
	if not (size and fx) then return end
	form.fx, form.size = true, max(G().MIN_SIZE, min(size + delta, top))
end

function Model.SetLevel(form, key, text) form[key] = text end

function Model.ToggleStyle(form, ps)
	if form.ps == ps then form.ps = nil else form.ps = ps end
end

-- The own listing a form edits, or nil.
local function edited(form)
	local rec = form.editing and G():Pending(form.editing)
	if rec and rec.status == "open" then return rec end
	return nil
end

-- An edit that changes the activity (or a listing of M9, without the leader's role) posts a new listing (SPEC-22 §3.8).
local function replaces(form, rec)
	return rec ~= nil and (rec.lr == nil or rec.kind ~= form.kind or rec.act ~= form.act)
end

-- The slots of a fixed size while editing: need (every role), the free places, and whether the leader may move them.
local function slotsOf(form, rec)
	local size, fx = effective(form)
	if not size or fx then return nil end
	local present = G():Present(form.role)
	local need, have = G().NeedFor(size, present)
	if size == rec.size and not rec.fx and form.role == rec.lr then
		need = {}
		for _, r in ipairs(G().ROLES) do need[r] = rec.need[r] or 0 end
		have = rec.have
	end
	if form.need then
		for _, r in ipairs(G().ROLES) do need[r] = form.need[r] or 0 end
	end
	return need, max(0, size - have)
end

-- Moves a free place: one more (`delta` 1) or one less (-1) of `role`, never more places than are free.
function Model.MoveSlot(form, role, delta)
	local rec = edited(form)
	if not rec then return false end
	local need, free = slotsOf(form, rec)
	if not need then return false end
	local value, sum = need[role] + delta, 0
	for _, r in ipairs(G().ROLES) do sum = sum + need[r] end
	if value < 0 or sum + delta > free then return false end
	need[role] = value
	form.need = need
	return true
end

-- A whole number of a level box: nil for an empty one, false for anything else that is not one.
local function level(form, key)
	return Model.Number(form[key])
end

-- What Groups:Post takes, from the form; or nil and the reason.
function Model.Spec(form)
	local size, fx = effective(form)
	if not size then return nil, "act" end
	local lo, hi = level(form, "min"), level(form, "max")
	if lo == false or hi == false then return nil, "level" end
	return { kind = form.kind, act = form.act, role = form.role, leads = compat().Group.Leads(),
		size = form.size and size or nil, fx = fx or nil, min = lo, max = hi, note = form.note, ps = form.ps }
end

-- The characters the note may have (SPEC-22 §3.6). While the form is not complete yet, the room of a short activity.
local function noteRoom(form)
	local spec = Model.Spec(form)
	if not spec then return G().MAX_NOTE end
	spec.leads = nil
	if not instance(spec.kind) and G().CleanText(spec.act, G().MAX_ACT) == "" then spec.act = "?" end
	spec.min, spec.max = nil, nil
	local room = G().NoteRoom(spec)
	if room <= 0 then
		spec.size, spec.fx = 40, true   -- a group already full: measured as the largest one
		if instance(spec.kind) then spec.size = nil end
		room = G().NoteRoom(spec)
	end
	return room > 0 and room or G().MAX_NOTE
end

local function wanted(need)
	local out = {}
	for _, r in ipairs(G().ROLES) do
		if (need[r] or 0) > 0 then out[#out + 1] = L["GRPC_N_" .. r:upper()]:format(need[r]) end
	end
	return concat(out, ", ")
end

local function requestsWaiting(id) return id and #G():Applicants(id) or 0 end

local function gameVisible(form)
	local GF = ns.GameFinder
	return GF ~= nil and instance(form.kind) and GF:Capable() == true and compat().LFG.ActivityFor(form.act) ~= nil
end

-- Everything the form shows:
--   title, categories, kinds (Other only), activities (instances) or text (a typed activity), roles, leads = { on, tip },
--   sizes = { { id, text, on } }, flex = { n, canLess, canMore } | nil, looking (a sentence), min, max, band = { lo, hi },
--   styles, room (of the note), game = { on } | nil, slots = { rows = { { role, text, n, canLess, canMore } }, left } | nil,
--   button = { text, enabled }, hint = { text, token } | nil (why the button is off, or what it will do), cancel (offer it)
function Model.FormInfo(form)
	local rec = edited(form)
	if form.editing and not rec then form.editing = nil end   -- closed or full meanwhile: a new listing
	local replace = replaces(form, rec)
	local leads = compat().Group.Leads()
	local own = Model.Own()
	local info = { editing = rec ~= nil, title = L[rec and "GRPC_EDIT_TITLE" or "GRPC_TITLE"], cancel = own ~= nil }

	info.categories = {}
	for i, c in ipairs(activities().CATEGORIES) do
		info.categories[i] = { id = c, text = c == "other" and L["GRPC_CAT_OTHER"] or Model.KindText(c), on = form.category == c }
	end
	if form.category == "other" then
		info.kinds = {}
		for i, k in ipairs(activities().KindsOf("other")) do info.kinds[i] = { id = k, text = Model.KindText(k) } end
	end
	if instance(form.kind) then
		info.activities = Model.ActivityList(form.kind)
	else
		info.text = { value = form.act or "", placeholder = L[form.kind == "help" and "GRPC_ZONE" or "GRPC_ACT_TEXT"] }
	end

	local can = canTake()
	info.roles = {}
	for _, choice in ipairs(Model.RoleChoices()) do
		if can[choice.id] then
			info.roles[#info.roles + 1] = { id = choice.id, text = choice.text, icon = choice.icon, on = form.role == choice.id }
		end
	end
	info.leads = { on = leads, tip = L[leads and "GRPC_LEADS_TIP" or "GRPC_LEADS_NOT_TIP"] }

	local size, fx, top, onlyFlex = effective(form)
	info.sizes = {}
	if size then
		if instance(form.kind) then
			if not onlyFlex then
				info.sizes[1] = { id = top, text = tostring(top), on = not fx }
			end
		else
			for i, n in ipairs(G().SIZES) do info.sizes[i] = { id = n, text = tostring(n), on = not fx and size == n } end
		end
		info.sizes[#info.sizes + 1] = { id = "flex", text = L["GRPC_FLEX"], on = fx }
		if fx then info.flex = { n = size, canLess = size > G().MIN_SIZE, canMore = size < top } end
	end

	local lo, hi = band(form)
	info.band = { lo = lo, hi = hi }
	info.min, info.max = form.min or "", form.max or ""
	info.styles = {}
	for i, ps in ipairs(G().STYLES) do info.styles[i] = { id = ps, text = Model.StyleText(ps), on = form.ps == ps } end
	info.room = noteRoom(form)
	if gameVisible(form) and leads then info.game = { on = form.game == true } end

	local have, left = 1, 0
	if size then
		if rec and not replace then
			local need, free = slotsOf(form, rec)
			have = rec.have
			if need then
				local sum = 0
				for _, r in ipairs(G().ROLES) do sum = sum + need[r] end
				left = free - sum
				info.slots = { rows = {}, left = left }
				for i, r in ipairs(G().ROLES) do
					info.slots.rows[i] = { role = r, text = Model.RoleText(r), n = need[r], canLess = need[r] > 0, canMore = left > 0 }
				end
				info.looking = wanted(need) ~= "" and L["GRPC_LOOKING"]:format(wanted(need)) or ""
			end
		else
			local need, there = G().NeedFor(size, G():Present(form.role))
			have = there
			info.looking = wanted(need) ~= "" and L["GRPC_LOOKING"]:format(wanted(need)) or ""
		end
		if fx then info.looking = L["GRPC_LOOKING_FLEX"]:format(size) end
		if have >= size then info.looking = L["GRPC_ERR_HAVE"] end
	end

	local text = rec and (replace and "GRPC_REPLACE" or "GRPC_SAVE")
		or (leads and (own and "GRPC_REPLACE" or "GRPC_CREATE") or "GRPC_ASK_LEADER")
	info.button = { text = L[text], enabled = true, save = text == "GRPC_SAVE" }
	local lmin, lmax = level(form, "min"), level(form, "max")
	local why
	if not leads and not rec and not G():LeaderWithAccord() then why = errorText("noaccord")
	elseif not size or (not instance(form.kind) and form.kind ~= "help" and G().CleanText(form.act, G().MAX_ACT) == "") then
		why = errorText("act")
	elseif not (form.role and can[form.role]) then why = errorText("role")
	elseif lmin == false or lmax == false or (lmin or lo) < lo or (lmax or hi) > hi or (lmin or lo) > (lmax or hi) then
		why = L["GRPC_ERR_BAND"]:format(lo, hi)
	elseif have >= size then why = errorText("have")
	elseif left ~= 0 then why = L["GRPC_SLOTS_LEFT"]:format(left)
	end
	if why then
		info.button.enabled = false
		info.hint = { text = why, token = "warn" }
	elseif own and (replace or not rec) then
		local n = requestsWaiting(own.id)
		info.hint = { text = n > 0 and L["GRPC_WILL_CLOSE_REQUESTS"]:format(n) or L["GRPC_WILL_CLOSE"], token = "warn" }
	end
	return info
end

local function listInGame(rec, text)
	local ok = ns.GameFinder:List(rec.id)
	return text .. " " .. L[ok and "GRP_GAME_LISTED" or "GRPC_GAME_FAILED"]
end

-- The click on Create, Save, Replace or Ask the leader. Returns true, text and what happened ("posted", "saved",
-- "proposed"), or false and a reason in words.
function Model.SubmitForm(form)
	local info = Model.FormInfo(form)
	if not info.button.enabled then return false, info.hint.text end
	local rec = edited(form)
	if rec and not replaces(form, rec) then
		local size, fx = effective(form)
		local changes = { size = size, fx = fx, lr = form.role, ps = form.ps or false, note = form.note,
			min = level(form, "min"), max = level(form, "max") }
		if form.need and not fx then changes.need = form.need end
		local ok, why = G():Update(rec.id, changes)
		gameClose()
		if not ok then return false, errorText(why) end
		return true, L["GRPC_SAVED"], "saved"
	end
	local spec, bad = Model.Spec(form)
	if not spec then return false, errorText(bad) end
	if rec then spec.leads = true end
	local posted, why = G():Post(spec)
	gameClose()
	if not posted then return false, errorText(why) end
	if spec.leads == false then return true, L["GRPC_PROPOSED"], "proposed" end
	local text = L["GRP_POSTED"]
	if form.game and gameVisible(form) then text = listInGame(posted, text) end
	return true, text, "posted"
end

---------------------------------------------------------------------------------------------------------------------
-- The player's own group and its requests
---------------------------------------------------------------------------------------------------------------------
local function number(id) return tonumber(id:match(":(%d+)$")) or 0 end

-- The listing the summary shows: the player's open one, else its newest one when that one is full (until `dismissed` or
-- until it goes), else nil.
function Model.OwnListing(dismissed)
	local open = Model.Own()
	if open then return open, "open" end
	local me = compat().Player.GUID()
	local last
	for _, e in ipairs(G():List()) do
		-- two listings of the same second: the id's counter tells which came later
		if e.rec.author == me and (not last or number(e.rec.id) > number(last.rec.id)) then last = e end
	end
	if last and last.status == "full" and last.rec.id ~= dismissed then return last.rec, "full" end
	return nil
end

local function className(file)
	for _, c in ipairs(file and compat().Classes() or {}) do
		if c.file == file then return c.name or "" end
	end
	return ""
end

local function personLine(name, classFile, lvl, role, invited)
	local line = L["GRPF_MEMBER"]:format(name, className(classFile), lvl or 0)
	if role then line = line .. " - " .. Model.RoleText(role) end
	if invited then line = line .. " - " .. L["GRPC_INVITED"] end
	return line
end

-- The lines of the summary's tooltip: the leader, the members of the game's group and the players accepted who have not
-- joined yet, with class, level and role.
local function memberLines(rec)
	local me = compat().Player
	local out = { { text = L["GRPF_MEMBERS"], token = "text-3" },
		personLine(escape(me.Name() or "?"), me.ClassFile(), me.Level(), rec.lr) }
	local g = G().DB()
	local kept = g and g.roles or {}
	local there = {}
	for _, m in ipairs(compat().Group.Roles and compat().Group.Roles() or {}) do
		local entry = m.guid and ns.Roster and ns.Roster:ByGUID(m.guid)
		local name = entry and entry.name or m.name
		there[name or ""] = true
		local role = m.role or (kept[name] and kept[name].r)
		out[#out + 1] = personLine(escape(G().ShortName(m.guid, m.name)), m.classFile, entry and entry.level, role)
	end
	local pending = {}
	for name, k in pairs(kept) do
		if not there[name] and not k.joined and now() - (k.at or 0) <= G().INVITE_WAIT then pending[#pending + 1] = name end
	end
	sort(pending)
	for _, name in ipairs(pending) do
		local entry = ns.Store:Member(name)
		local e = entry and ns.Roster and ns.Roster:ByGUID(entry.guid)
		out[#out + 1] = personLine(escape(G().ShortName(entry and entry.guid, name)), e and e.classFile, e and e.level,
			kept[name].r, true)
	end
	return out
end

-- The compact summary: { id, title, line, full, status, slots (Model.Slots), words = { "icon Tank 1/1", ... }, note, tip }.
function Model.Summary(rec)
	rec = G():Pending(rec.id) or rec
	local status = G():Status(rec)
	local full = status == "full"
	local slots = Model.Slots(rec)
	local line = { L["GRPC_PLAYERS"]:format(rec.have, rec.size) }
	if slots.kind == "flex" then line[#line + 1] = L["GRPC_FLEX"] end
	if rec.ps then line[#line + 1] = Model.StyleText(rec.ps) end
	if full then line[#line + 1] = L["GRP_STATUS_FULL"] end
	local words = {}
	if slots.kind == "flex" then
		words[1] = L["GRPF_ANY_ROLE"]
	else
		for _, g in ipairs(slots.groups) do
			if g.role then
				local label = Model.RoleLabel(g.role)
				if slots.kind == "need" then words[#words + 1] = L["GRPF_WANTED"]:format(label, g.free)
				elseif rec.lr then words[#words + 1] = L["GRPF_SLOT"]:format(label, g.taken, g.taken + g.free) end
			end
		end
	end
	return { id = rec.id, rec = rec, full = full, status = status, slots = slots, words = words,
		title = L["GRP_ACT_CHOICE"]:format(escape(G().ActivityName(rec)), Model.LevelsText(rec)),
		line = concat(line, " - "), note = rec.note and escape(rec.note) or nil, tip = memberLines(rec) }
end

-- The waiting requests of `rec`, the newest first: { name (the key), short, classFile, who ("60 Priest"), role, message,
-- age, canMessage }.
function Model.Requests(rec)
	local out = {}
	if not rec then return out end
	for _, a in ipairs(G():Applicants(rec.id)) do
		local e = ns.Roster and a.guid and ns.Roster:ByGUID(a.guid)
		local lvl = a.l or (e and e.level)
		table.insert(out, 1, { id = rec.id, name = a.name, short = escape(G().ShortName(a.guid, a.name)),
			classFile = e and e.classFile, role = a.r,
			who = L["GRPC_WHO"]:format(lvl or 0, className(e and e.classFile)),
			message = a.c and escape(a.c) or nil, age = ns.Provenance.AgeText(max(0, now() - a.at)),
			canMessage = G():CanMessage(rec.id, a.name) })
	end
	return out
end

-- The leader's click that answers a request: Accept invites there (GRP-07).
function Model.Answer(name, accept, message)
	local own = Model.Own()
	if not own then return false, Model.ErrorText("missing") end
	if accept then
		local ok, why = G():Accept(own.id, name, message)
		gameClose()
		if ok then return true, L["GRP_ACCEPTED_DONE"] end
		return false, Model.ErrorText(why)
	end
	local ok, why = G():Decline(own.id, name, message)
	if ok then return true, L["GRPC_DECLINED"] end
	return false, Model.ErrorText(why)
end

function Model.Delist()
	local ok, text = Model.Close()
	return ok, ok and L["GRPC_DELISTED"] or text
end

---------------------------------------------------------------------------------------------------------------------
-- The proposal of a member who does not lead (SPEC-22 §5)
---------------------------------------------------------------------------------------------------------------------
-- The band over the right half: nil, or { text, held (the leader's: Review and Dismiss), done (answered: OK) }.
function Model.ProposalInfo()
	local p = G():Proposal()
	if not p then return nil end
	local f = p.f
	local what = escape(G().ActivityName(f))
	if p.sent then
		local name = escape(G().ShortName(p.guid, p.to))
		if p.answer then return { text = L["GRPC_PROPOSAL_NO"]:format(name), done = true, p = p } end
		return { text = L["GRPC_PROPOSAL_SENT"]:format(what, name), p = p }
	end
	local size = f.size or G().AutoSize(f.kind, f.act)
	local players = f.fx and L["GRPC_FLEX"] or L["GRPC_N_PLAYERS"]:format(size or 5)
	return { text = L["GRPC_PROPOSAL_HELD"]:format(escape(G().ShortName(p.guid, p.from)), what, players), held = true, p = p }
end

function Model.DismissProposal() return G():DismissProposal() end
function Model.WithdrawProposal() return G():WithdrawProposal() end
