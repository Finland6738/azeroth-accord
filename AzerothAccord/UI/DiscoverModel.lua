-- DiscoverModel: the rules of the guild-less home as plain Lua, no frames (M20.5; SPEC-25 §9.2, §9.3, §11; SPEC-10
-- Q147, Q150, Q151, Q159, Q160, Q173-Q180). UI/Discover.lua and UI/DiscoveredGuilds.lua draw what this module says; the
-- tests run it without a client. Lua 5.1 (no bit operators: masks use arithmetic).
-- Adapted from Azeroth Guild Finder (UI/GuildPageModel.lua, UI/BrowseModel.lua and UI/FilterModel.lua), same owner,
-- GPL-3.0 (ADR 0018): the requirements checked against the character, "they are looking for your class", the filters
-- and their matching, on Accord's public profile (the answer of Net/Discovery.lua) instead of Guild Finder's listing.
-- Not ported: the contact characters and every whisper (DIS-06), the minimum of active members (the list is short and
-- made by the player), the catalog's states.
--
--   Model.Player()                         the character: { level, classID, ilvl, faction }
--   Model.WantedRoles(p, player) / WantsClass(p, player) / Requirements(p, player)
--   Model.Lines(card, p, ctx)              the lines of the profile panel: ProfileEditor.PreviewLines with the asker's
--                                          own lines (the age of the answer, "looking for your class", ✓ and ✗)
--   Model.Panel(request, ctx)              what the Discover page shows for the latest request (or for a guild opened from
--                                          the list): { kind, title, text, entry, game, ... }
--   Model.Defaults() / Reset() / Sanitize(raw, player) / Count(state) / ActiveList(state) / Compile(state, ctx)
--                                          the filters of Discovered guilds (Guild Finder's model; all off by default)
--   Model.Rows(entries, ctx)               the rows of the list: { id, name, faction, pace, acts, rec, reqs, found, updated }
--   Model.InSegment(entry, segment) / Model.NewCount(entries, since)
--                                          Find a guild (M24.5, SPEC-25 §16.6): "all" | "discovered" | "catalog", and the
--                                          guilds that arrived on their own since the last look
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.DiscoverModel, ns.modules = Model, ns.modules or {}
ns.modules.DiscoverModel = Model

local type, pairs, ipairs, tonumber, tostring, next = type, pairs, ipairs, tonumber, tostring, next
local floor, min, max = math.floor, math.min, math.max
local concat = table.concat

local function E() return ns.ProfileEnums end
local function PM() return ns.ProfileEditorModel end
local function tr(key) return ns.L and ns.L[key] or key end

---------------------------------------------------------------------------------------------------------------------
-- The character
---------------------------------------------------------------------------------------------------------------------
function Model.Player()
	local P = ns.Compat and ns.Compat.Player
	local out = {}
	if not P then return out end
	out.level = P.Level and P.Level() or nil
	out.classID = P.ClassID and P.ClassID() or nil
	out.ilvl = P.ItemLevel and P.ItemLevel() or nil
	out.faction = P.Faction and P.Faction() or nil
	return out
end

-- The roles of the character's class the guild looks for (a mask 0..15): what is named for the class plus what is named
-- for any class, reduced to the roles the class can play. 0 when the class is not wanted or nothing is known.
function Model.WantedRoles(p, player)
	if type(p) ~= "table" or type(p.want) ~= "table" or not (player and player.classID) then return 0 end
	if p.rec == E().RECRUITING.CLOSED then return 0 end
	local mask = 0
	for _, id in ipairs({ player.classID, 0 }) do
		local m = p.want[id]
		if type(m) == "number" then mask = mask + (m - E().MaskAnd(mask, m)) end
	end
	return E().MaskAnd(mask, E().ValidRoles(player.classID))
end

-- true when the guild wants the character's class (or any class), false when it names classes and not this one, nil
-- when nothing is known.
function Model.WantsClass(p, player)
	if type(p) ~= "table" or type(p.want) ~= "table" or next(p.want) == nil or not (player and player.classID) then return nil end
	return p.want[0] ~= nil or p.want[player.classID] ~= nil
end

-- Level and item level against the guild's minimums: { levelOk, ilvlOk, ok } (nil = unknown, true when not required);
-- `ok` is false as soon as one requirement is known to fail.
function Model.Requirements(p, player)
	local r = {}
	p = type(p) == "table" and p or {}
	if type(p.minL) == "number" and p.minL > 1 then
		if player and player.level then r.levelOk = player.level >= p.minL end
	else
		r.levelOk = true
	end
	if type(p.minI) == "number" and p.minI > 0 then
		if player and player.ilvl then r.ilvlOk = player.ilvl >= p.minI end
	else
		r.ilvlOk = true
	end
	if r.levelOk == false or r.ilvlOk == false then r.ok = false
	elseif r.levelOk == nil or r.ilvlOk == nil then r.ok = nil
	else r.ok = true end
	return r
end

---------------------------------------------------------------------------------------------------------------------
-- The lines of the panel
---------------------------------------------------------------------------------------------------------------------
-- A requirement's line: the icon and the word (never the colour alone, SPEC-25 §11), nothing when the client does not say.
local function mark(ok)
	if ok == true then return "check", tr("DISC_REQ_MET"), "ok" end
	if ok == false then return "close", tr("DISC_REQ_NOT_MET"), "err" end
	return nil, nil, "text-1"
end

-- The lines of the profile panel (SPEC-25 §9.2). card = ProfileEditorModel.Card of the answer, p = its profile. ctx:
-- player (Model.Player()), now (server time), got (when the answer was received), unconfirmed (the guild's name was not
-- confirmed by the game, Q150), viewer = "outsider" (default) | "member" (the read-only view of the guild's own profile:
-- no requirements checked, no "your class", no age of an answer).
-- Each line: { id, font, token, text, gap, tip, icon? (a glyph before the text), copy? (a field to copy: the Discord link) }.
function Model.Lines(card, p, ctx)
	ctx = ctx or {}
	local base = ns.ProfileEditor and ns.ProfileEditor.PreviewLines(card, { now = ctx.now }) or {}
	if not card then return base end
	local outsider = ctx.viewer ~= "member"
	local player = ctx.player or {}
	local req = Model.Requirements(p, player)
	local out = {}
	local function push(line) out[#out + 1] = line end
	for _, line in ipairs(base) do
		if line.id == "name" then
			push(line)
			if outsider and ctx.unconfirmed then
				push({ id = "unconfirmed", font = "Small", token = "warn", text = tr("DISC_UNCONFIRMED_LINE"), gap = 2,
					icon = "warning", tip = { tr("DISC_UNCONFIRMED_LINE"), tr("DISC_UNCONFIRMED_TIP") } })
			end
		elseif line.id == "dates" then
			push(line)
			if outsider and type(ctx.got) == "number" and ctx.now then
				push({ id = "received", font = "Small", token = "text-3",
					text = tr("DISC_RECEIVED"):format(PM().AgeText(max(0, ctx.now - ctx.got))), gap = 2 })
			end
		elseif line.id == "lookingStatus" then
			push(line)
			local wanted = outsider and Model.WantedRoles(p, player) or 0
			if wanted > 0 then
				local roles = {}
				for _, bit in ipairs(E().RoleList(wanted)) do roles[#roles + 1] = E().RoleLabel(bit) end
				local className = E().ClassLabel(player.classID) or "?"
				push({ id = "wantsYou", font = "BodyMedium", token = "ok", icon = "person_check",
					text = tr("DISC_WANTS_YOU"):format(className, concat(roles, ", ")), gap = 4 })
			end
		elseif (line.id == "minL" or line.id == "minI") and outsider then
			local ok = req.ilvlOk
			if line.id == "minL" then ok = req.levelOk end   -- not `and/or`: false would fall through
			local icon, word, token = mark(ok)
			local mine = line.id == "minL" and player.level or player.ilvl
			local text = line.text
			if word then text = text .. " · " .. word end
			if mine then text = text .. " · " .. tr(line.id == "minL" and "DISC_REQ_YOU_LEVEL" or "DISC_REQ_YOU_ILVL"):format(mine) end
			push({ id = line.id, font = line.font, token = token, text = text, gap = line.gap, icon = icon })
		elseif line.id == "discord" then
			push({ id = "discord", font = "Mono", token = "text-1", text = line.text, gap = line.gap, copy = true })
		else
			push(line)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- What the Discover page shows
---------------------------------------------------------------------------------------------------------------------
-- The state of the page for `request` (Discovery:Current(), or nil) and ctx: opened (a guild picked in the list: an
-- entry of Discovered), refused = { why, left, name } (the last Ask that was refused), now.
-- { kind = "empty" | "asking" | "data" | "none" | "noanswer" | "list", title, text, entry?, game?, wait? }
--   empty     no request yet: how to ask (the menu entry and its fallbacks)
--   asking    waiting for the answer: "Asking Name…" and the seconds
--   data      a profile (the answer, or the copy held for `same`): entry
--   none      the guild uses Accord and has published nothing
--   noanswer  no answer within 15 s: the game's information (DIS-09), and the copy held if there is one
--   list      a guild opened from Discovered guilds: entry
function Model.Panel(request, ctx)
	ctx = ctx or {}
	local out = {}
	local refused = ctx.refused
	if refused and refused.why == "wait" then
		out.wait = tr("DISC_PANEL_WAIT"):format(refused.name or "?", max(1, math.ceil((refused.left or 60) / 60)))
	elseif refused and refused.why == "busy" then
		out.wait = tr("DISC_BUSY"):format(max(1, math.ceil((refused.left or 60) / 60)))
	end
	if ctx.opened then
		out.kind, out.entry = "list", ctx.opened
		return out
	end
	if type(request) ~= "table" then
		out.kind, out.title, out.text = "empty", tr("DISC_PANEL_EMPTY"), tr("DISC_PANEL_EMPTY_TEXT")
		return out
	end
	out.name = ns.Compat.ShownName(request.name)
	if request.status == "asking" then
		out.kind, out.title = "asking", tr("DISC_PANEL_ASKING"):format(out.name or "?")
		local left = max(0, (ns.Discovery and ns.Discovery.WAIT or 15) - max(0, (ctx.clock or 0) - (request.at or 0)))
		out.text = tr("DISC_PANEL_ASKING_TEXT"):format(floor(left + 0.5))
	elseif request.status == "data" and request.held then
		out.kind, out.entry = "data", request.held
	elseif request.status == "none" then
		out.kind = "none"
		out.title = request.guildName and tr("DISC_NONE"):format(request.guildName) or tr("DISC_NONE_UNNAMED")
		out.text = tr("DISC_PANEL_NONE_TEXT")
	else
		out.kind, out.title = "noanswer", tr("DISC_NO_ANSWER")
		out.game = ns.Discovery and ns.Discovery.GameLine(request) or nil
		out.text = tr("DISC_PANEL_NOANSWER_TEXT")
		out.entry = request.gameGuild and ns.Discovered and ns.Discovered:Find(request.gameGuild) or nil
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Filters of Discovered guilds (Guild Finder's UI/FilterModel.lua)
---------------------------------------------------------------------------------------------------------------------
-- The state (kept for the session, Q177): every field is a number or a boolean.
--   recruiting  only guilds that recruit (rec ~= 0)        myClass  the guild wants my class or any class
--   reqs        my level and item level meet the minimums  newb     new player friendly
--   roles       mask of the roles (Tank 1, Healer 2, Melee 4, Ranged 8): one in common with what the guild wants
--   langs       mask of the languages: one in common       paces    mask of the commitments (bit pace-1)
--   acts        mask of the activities: one in common      days     Monday = bit 0 ... Sunday = bit 6, in MY time
--   timeFrom, timeTo   minutes 0..1439 or nil, in MY time: the play time overlaps
Model.DAYS = 127
Model.ORDER = { "recruiting", "myClass", "reqs", "newb", "roles", "langs", "paces", "acts", "days", "time" }

local function hasBit(mask, n) return floor(mask / 2 ^ n) % 2 == 1 end
local function share(a, b, bits)
	if a == 0 or b == 0 then return false end
	for n = 0, bits - 1 do
		if hasBit(a, n) and hasBit(b, n) then return true end
	end
	return false
end
local function intIn(v, top, default)
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return default end
	return max(0, min(top, floor(v)))
end
local function bool(v) return v == true end
Model.HasBit, Model.Share = hasBit, share

-- Every filter off (SPEC-25 §9.3: the list is short and made by the player).
function Model.Defaults()
	return { recruiting = false, myClass = false, reqs = false, newb = false, roles = 0, langs = 0, paces = 0, acts = 0,
		days = 0, timeFrom = nil, timeTo = nil }
end
Model.Reset = Model.Defaults

-- A state with the unknown keys dropped, wrong types and numbers out of range replaced, the roles reduced to those the
-- character's class can play.
function Model.Sanitize(raw, player)
	raw = type(raw) == "table" and raw or {}
	local s = { recruiting = bool(raw.recruiting), myClass = bool(raw.myClass), reqs = bool(raw.reqs), newb = bool(raw.newb),
		roles = intIn(raw.roles, E().ROLE_MASK, 0), langs = intIn(raw.langs, E().LANGUAGE_MASK, 0),
		paces = intIn(raw.paces, 2 ^ E().PACE_COUNT - 1, 0), acts = intIn(raw.acts, 2 ^ E().ACTIVITY_COUNT - 1, 0),
		days = intIn(raw.days, Model.DAYS, 0) }
	if raw.timeFrom ~= nil then s.timeFrom = intIn(raw.timeFrom, 1439, nil) end
	if raw.timeTo ~= nil then s.timeTo = intIn(raw.timeTo, 1439, nil) end
	if player and player.classID then s.roles = E().FilterRoles(player.classID, s.roles) end
	return s
end

-- Windows of minutes 0..1439 (the end exclusive; end < start wraps over midnight; start == end is the whole day).
function Model.Windows(s, e)
	if s == e then return { { 0, 1440 } } end
	if s < e then return { { s, e } } end
	return { { s, 1440 }, { 0, e } }
end

function Model.Overlap(s1, e1, s2, e2)
	for _, a in ipairs(Model.Windows(s1, e1)) do
		for _, b in ipairs(Model.Windows(s2, e2)) do
			if max(a[1], b[1]) < min(a[2], b[2]) then return true end
		end
	end
	return false
end

-- The window the filter asks for, or nil. Only a start runs to midnight, only an end starts at midnight; equal bounds are
-- the whole day, which narrows nothing.
function Model.TimeWindow(state)
	local from, to = state.timeFrom, state.timeTo
	if from == nil and to == nil then return nil end
	from, to = from or 0, to or 0
	if from == to then return nil end
	return from, to
end

function Model.IsActive(state, id)
	if id == "time" then return Model.TimeWindow(state) ~= nil end
	local v = state[id]
	if type(v) == "boolean" then return v end
	return type(v) == "number" and v > 0
end

function Model.ActiveList(state)
	local out = {}
	for _, id in ipairs(Model.ORDER) do
		if Model.IsActive(state, id) then out[#out + 1] = id end
	end
	return out
end

function Model.Count(state) return #Model.ActiveList(state) end

local function wantedAny(p, classID)
	local want = p.want
	if type(want) ~= "table" then return 0 end
	local mask = 0
	for id, roles in pairs(want) do
		if type(roles) == "number" and (id == 0 or classID == nil or id == classID) then
			for _, r in ipairs(E().ROLES) do
				if E().HasRole(roles, r.bit) and not E().HasRole(mask, r.bit) then mask = mask + r.bit end
			end
		end
	end
	return mask
end

local function languagesOf(p)
	local mask = type(p.lang) == "number" and floor(p.lang) or 0
	local bit = type(p.lang1) == "number" and E().LanguageBit(p.lang1)
	if bit and not hasBit(mask, p.lang1 - 1) then mask = mask + bit end
	return mask
end

local function activitiesOf(p)
	local mask = 0
	for _, id in ipairs(type(p.tags) == "table" and p.tags or {}) do
		if E().IsActivity(id) and not hasBit(mask, id - 1) then mask = mask + 2 ^ (id - 1) end
	end
	return mask
end

-- The filters as one function of an entry of Discovered (its profile `p`), or nil when none is on. ctx: player
-- (Model.Player()), offset (minutes of the player's zone from UTC).
function Model.Compile(state, ctx)
	ctx = ctx or {}
	local player = ctx.player or {}
	local offset = ctx.offset or 0
	local checks = {}
	local function add(fn) checks[#checks + 1] = fn end
	if state.recruiting then add(function(p) return type(p.rec) == "number" and p.rec ~= E().RECRUITING.CLOSED end) end
	if state.myClass and player.classID then
		local id = player.classID
		add(function(p) return p.rec ~= E().RECRUITING.CLOSED and type(p.want) == "table" and (p.want[id] ~= nil or p.want[0] ~= nil) end)
	end
	if state.reqs then add(function(p) return Model.Requirements(p, player).ok ~= false end) end   -- unknown is no failure
	if state.newb then add(function(p) return p.newb == true end) end
	local roles = state.roles
	if player.classID then roles = E().FilterRoles(player.classID, roles) end
	if roles > 0 then add(function(p) return share(roles, wantedAny(p, player.classID), 4) end) end
	if state.langs > 0 then
		local mask = state.langs
		add(function(p) return share(mask, languagesOf(p), E().LANGUAGE_COUNT) end)
	end
	if state.paces > 0 then
		local mask = state.paces
		add(function(p) return E().IsPace(p.pace) and hasBit(mask, p.pace - 1) end)
	end
	if state.acts > 0 then
		local mask = state.acts
		add(function(p) return share(mask, activitiesOf(p), E().ACTIVITY_COUNT) end)
	end
	-- days and times: the profile says them in UTC, compared in the player's time zone
	local from, to = Model.TimeWindow(state)
	local days = state.days
	if days > 0 or from then
		add(function(p)
			local ld, l0, l1 = PM().ToLocal(p.days, p.t0, p.t1, offset)
			if days > 0 and not (type(ld) == "number" and share(days, floor(ld), 7)) then return false end
			if from and not (l0 ~= nil and l1 ~= nil and Model.Overlap(from, to, l0, l1)) then return false end
			return true
		end)
	end
	if #checks == 0 then return nil end
	return function(p)
		if type(p) ~= "table" then return false end
		for i = 1, #checks do
			if not checks[i](p) then return false end
		end
		return true
	end
end

-- One profile against a state (tests).
function Model.Matches(state, p, ctx)
	local fn = Model.Compile(state, ctx)
	return fn == nil or fn(p) == true
end

---------------------------------------------------------------------------------------------------------------------
-- The rows of Discovered guilds
---------------------------------------------------------------------------------------------------------------------
-- The segment of Find a guild: *Catalogue* are the guilds that arrived on their own (`cat`), *Discovered* the others.
Model.SEGMENTS = { "all", "discovered", "catalog" }
function Model.InSegment(entry, segment)
	if segment == "catalog" then return entry.cat == true end
	if segment == "discovered" then return entry.cat ~= true end
	return true
end

-- How many guilds of `entries` arrived on their own after `since` (Q278).
function Model.NewCount(entries, since)
	local n = 0
	for _, e in ipairs(entries or {}) do
		if e.cat == true and (e.found or 0) > (since or 0) then n = n + 1 end
	end
	return n
end

-- entries = Discovered:List(); ctx: player, now, offset, state (the filters), catalog (Find a guild: `segment` narrows
-- the rows, and a guild of the catalogue shows no logo in the list). Each row: { id, name, faction, factionText,
-- emb, logo (#401), pace, paceText, acts, rec, recText, reqs (true | false | nil), reqsText, found, foundText, updated, updatedText,
-- stale, entry }; only the rows the filters keep.
function Model.Rows(entries, ctx)
	ctx = ctx or {}
	local player = ctx.player or Model.Player()
	local keep = ctx.state and Model.Compile(ctx.state, { player = player, offset = ctx.offset }) or nil
	local now = ctx.now or 0
	local stale = ns.Discovered and ns.Discovered.STALE or 30 * 86400
	local out = {}
	for _, e in ipairs(entries or {}) do
		local p = e.p or {}
		if (not keep or keep(p)) and (not ctx.catalog or Model.InSegment(e, ctx.segment)) then
			local logo = e.lc
			-- owner, 2026-12-04: a guild that entered on its own shows no logo in the list
			if ctx.catalog and e.cat == true then logo = nil end
			local row = { id = e.id, name = e.g, faction = e.f, emb = p.emb, logo = logo, pace = p.pace, rec = p.rec, entry = e }
			row.cat = ctx.catalog == true and e.cat == true
			row.factionText = e.f == "Horde" and tr("GPED_FACTION_HORDE") or tr("GPED_FACTION_ALLIANCE")
			row.paceText = E().PaceLabel(p.pace) or ""
			local acts = {}
			for i, id in ipairs(p.tags or {}) do acts[i] = E().ActivityLabel(id) end
			row.acts = concat(acts, ", ")
			row.recText = E().RecruitingLabel(p.rec) or ""
			row.reqs = Model.Requirements(p, player).ok
			row.reqsText = tr(row.reqs == true and "DISC_REQ_MET" or row.reqs == false and "DISC_REQ_NOT_MET" or "DISC_REQ_UNKNOWN")
			row.found = e.found
			row.foundText = PM().DayText(e.found)
			row.updated = e.got
			row.updatedText = PM().AgeText(max(0, now - (e.got or now)))
			row.stale = (now - (e.got or now)) > stale
			out[#out + 1] = row
		end
	end
	return out
end

if ns.addon then ns.addon.DiscoverModel = Model end
