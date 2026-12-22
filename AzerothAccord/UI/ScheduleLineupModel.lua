-- ScheduleLineupModel: what the line-up of a guild event says and does, without a frame (M32.6; SPEC-30 §4.3, §5; EVT-30, EVT-32 to EVT-39).
-- Lua 5.1, tested offline. Only while the switch `schedule` is on (on since M32.7b).
--
-- The DRAFT is the line-up while an organiser moves players: the text that the record will have (GuildEvents: "<group><role>[+]<character>"), kept
-- on this computer in the guild's own table (GuildKey:Data().lineups[key] = { p = text, seen = the saved line-up it began from }). It is never sent,
-- stays after a /reload and goes when it is saved, when it is the saved one again, and with its event. Only LM.Save sends: one record (EVT-34).
-- Who has a place, who waits and why is GuildEvents:Standing's, asked with the draft in place of the saved line-up; who may write is GE.CanEdit's;
-- what a line-up may hold is GE.Places'. This file adds no rule of its own but one character for each player.
--
-- Groups: 1 to 8, five places each; 0 the reserve, in its order; 9 not taken (a member run only).
--   LM.Access(card model) -> "edit" | "read" | "fdcp" | nil      LM.Model(key) -> what the page shows (below) | nil
--   LM.Move(key, char, group | nil, before) -> true | nil, reason, character      nil: out of the line-up; `before`: the character it was put on
--   LM.SetRole(key, char, letter), LM.Fill(key) -> plan | nil, "nothing", LM.Clear(key), LM.Restore(key) (the saved one again), LM.Undo(key)
--   LM.Save(key) -> { rec } | { why, text }      LM.Command(model, text, nth) -> { person, group, text }: the field of the keyboard
--   LM.Look(key, done): who of the season has not answered, who is away, the MS2 (officers; spread over the frames)      LM.Text(reason, character)
-- The model: { key, m = ScheduleCard.Model, access, edit, run, groups = { [0..9] = { person } }, shown = groups to draw, free = { person }, roles =
--   { { letter, role, n, max, short } }, offers = { { letter, people } }, silent, away = { person }, placed, limit, saved, unsaved = moves not saved,
--   newer = somebody saved another one meanwhile, canUndo, night = { date, raid, bench } of FDCP }. A person: ScheduleCard.Person's fields, and role,
--   group, hand, left, free = true when not placed.
local ADDON_NAME, ns = ...
ns = ns or {}
local LM = {}
ns.ScheduleLineupModel, ns.modules = LM, ns.modules or {}
ns.modules.ScheduleLineupModel = LM

local L = ns.L
local type, ipairs, pairs, next, tostring, tonumber, max, min, ceil = type, ipairs, pairs, next, tostring, tonumber, math.max, math.min, math.ceil

LM.GROUPS, LM.SEATS = 8, 5
LM.RESERVE, LM.NOT_TAKEN = 0, 9
LM.ORDER = { 1, 2, 3, 4, 5, 6, 7, 8, 0, 9 }
LM.UNDO = 30              -- steps back, for this session
LM.undo = {}              -- key -> the texts before each step
LM.side = {}              -- key -> { silent, away, second }: what LM.Look found

local function GE() return ns.GuildEvents end
local function Card() return ns.ScheduleCard end
local function V() return ns.ScheduleView end
local LETTERS = { "t", "h", "m", "r" }
local LETTER = { tank = "t", healer = "h", melee = "m", ranged = "r" }

---------------------------------------------------------------------------------------------------------------------
-- The draft
---------------------------------------------------------------------------------------------------------------------
-- What the saved record is, so that a newer one is known: "none" without one.
local function stampOf(rec) return rec and ("%s:%s:%s"):format(tostring(rec.author), tostring(rec.time), tostring(rec.rev)) or "none" end

local function drafts(make)
	local data = ns.GuildKey and ns.GuildKey:Current() and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.lineups) ~= "table" then
		if not make then return nil end
		data.lineups = {}
	end
	return data.lineups
end

-- The text of a list of places: group after group, in the order inside each.
local function textOf(list)
	local out = {}
	for _, group in ipairs(LM.ORDER) do
		for _, one in ipairs(list) do
			if one.group == group then out[#out + 1] = group .. one.role .. (one.hand and "+" or "") .. one.char:gsub("^Player%-", "") end
		end
	end
	return table.concat(out, " ")
end
LM.TextOf = textOf

local function isRun(key) local x = GE().Key(GE().EventId(key)) return x ~= nil and x.kind == "m" end
local function savedText(key)
	local rec = GE():Lineup(key)
	return textOf(rec and GE().Places(rec.p, isRun(key)) or {}), rec
end

-- The draft of an event: its text and what it began from; nil without one, or when it is not one any more.
function LM.Draft(key)
	local all = drafts()
	local d = all and all[key]
	if type(d) ~= "table" or type(d.p) ~= "string" or not GE().Places(d.p, isRun(key)) then return nil end
	return d.p, d.seen
end

-- The places as they are on this computer now: the draft's, or the saved ones.
function LM.List(key)
	local text = LM.Draft(key) or savedText(key)
	return GE().Places(text, isRun(key)) or {}, text
end

local function forget(key)
	local all = drafts()
	if all then all[key] = nil end
end

-- Keeps `text` as the draft; the same as the saved line-up it is none. Drafts of events that are gone go with it.
local function keep(key, text)
	local saved, rec = savedText(key)
	local all = drafts(true)
	if not all then return end
	for k in pairs(all) do if not GE():Event(k) then all[k] = nil end end
	if text == saved then all[key] = nil return end
	all[key] = { p = text, seen = all[key] and all[key].seen or stampOf(rec) }
end

-- One step: what was there before can come back with Undo.
local function step(key, list)
	local was, text = select(2, LM.List(key)), textOf(list)
	if was == text then return true end
	local back = LM.undo[key] or {}
	LM.undo[key] = back
	back[#back + 1] = was
	if #back > LM.UNDO then table.remove(back, 1) end
	keep(key, text)
	return true
end

-- How many players stand somewhere else, or play another role, than in the saved line-up; at least 1 when only the order changed.
local function moves(a, b)
	if a == b then return 0 end
	local was, n = {}, 0
	for _, one in ipairs(GE().Places(b, true) or {}) do was[one.char] = one.group .. one.role end
	for _, one in ipairs(GE().Places(a, true) or {}) do
		if was[one.char] ~= one.group .. one.role then n = n + 1 end
		was[one.char] = nil
	end
	for _ in pairs(was) do n = n + 1 end
	return max(1, n)
end

function LM.Unsaved(key)
	local text = LM.Draft(key)
	return text and moves(text, (savedText(key))) or 0
end

---------------------------------------------------------------------------------------------------------------------
-- What is shown
---------------------------------------------------------------------------------------------------------------------
-- What this player finds on the page of the line-up; nil: there is none for them. `m`: ScheduleCard.Model.
function LM.Access(m)
	if not (m and m.st) then return nil end
	if GE().ByFDCP(m.e) then return (m.canEdit or LM.Night(m.e) ~= nil) and "fdcp" or nil end
	if m.canEdit and m.ends then return "edit" end
	return m.st.line and "read" or nil
end

-- FDCP's night, when it gives one to this client (officers) and it is of the day of the event (EVT-39). Nothing of it is kept.
function LM.Night(e)
	local F, I = ns.FDCP, ns.Integrations
	local state = F and I and I:State("fdcp")
	local n = state and state.level == 1 and F.Ready() and F.Night() or nil
	if not n or tostring(n.date) ~= ns.Dates.IsoStamp(e.s):sub(1, 10) then return nil end
	return n
end

-- The role that a player is put in without an answer: the season's MS1, else the first one of the class.
local function roleOf(char, classFile, second)
	local own = second and second[ns.RaidHelper.AccountKey(char)]
	local first
	for _, s in ipairs(Card().Specs(classFile)) do
		if own and own.ms1 and s.role == LETTER[own.ms1] then return s.role end
		first = first or s.role
	end
	return first or "m"
end

-- The roles that a class may have, as letters in the usual order; `now` is always one of them.
function LM.RolesOf(classFile, now)
	local can, out = {}, {}
	for _, s in ipairs(Card().Specs(classFile)) do can[s.role] = true end
	for _, letter in ipairs(LETTERS) do if can[letter] or letter == now or next(can) == nil then out[#out + 1] = letter end end
	return out
end

local function plain(char)   -- somebody without an answer: only a name
	local name, classFile = V().Who(char)
	return { char = char, name = name, classFile = classFile, tip = { V().Escape(name) }, text = "", token = "text-3" }
end

local ANSWER_ICON = { l = "late", t = "tentative", r = "reserve" }

function LM.Model(key)
	local text, seen = nil, nil
	if GE().CanEdit(key) then text, seen = LM.Draft(key) end
	local m = Card().Model(key, text)   -- the places are worked out once, with the draft in them
	if m and text and LM.Access(m) ~= "edit" then text, m = nil, Card().Model(key) end
	if not m then return nil end
	local out = { key = key, m = m, access = LM.Access(m), run = m.x.kind == "m", groups = {}, free = {}, roles = {}, offers = {}, silent = {}, away = {}, placed = 0,
		limit = m.e.m, shown = 0, unsaved = 0 }
	out.edit = out.access == "edit"
	for _, g in ipairs(LM.ORDER) do out.groups[g] = {} end
	if not m.st then out.loading = true return out end
	if out.access == "fdcp" then
		local n = LM.Night(m.e)
		if n then
			out.night = { date = n.date, raid = {}, bench = {} }
			for _, list in ipairs({ "raid", "bench" }) do
				for i, name in ipairs(n[list]) do
					local member = ns.Roster:ByName(name)
					out.night[list][i] = { char = member and member.guid, name = member and member.short or name:match("^([^%-]+)") or name, classFile = member and member.classFile,
						tip = { V().Escape(name) }, text = "", token = "text-3" }
				end
			end
		end
		return out
	end
	local saved, rec = savedText(key)
	out.saved = rec
	local st = m.st
	if text then out.unsaved, out.newer = moves(text, saved), seen ~= stampOf(rec) end
	out.canUndo = out.edit and LM.undo[key] ~= nil and #LM.undo[key] > 0
	local side = out.edit and LM.side[key] or {}
	local placed, counts, top = {}, { t = 0, h = 0, m = 0, r = 0 }, 0
	for _, one in ipairs(GE().Places(text or saved, true) or {}) do
		local row = st.rows[one.char] or { char = one.char, role = one.role, group = one.group, hand = one.hand or nil }
		local p = Card().Person(m, row, "role")   -- the words of the card
		p.role, p.group, p.hand, p.left, p.rec = one.role, one.group, row.hand, row.left, row.rec
		if not p.icon and p.hand and not p.left then p.byHand = true end
		local list = out.groups[one.group]
		list[#list + 1] = p
		placed[one.char], placed[ns.RaidHelper.AccountKey(one.char)] = true, true
		if one.group >= 1 and one.group <= LM.GROUPS then
			out.placed, counts[one.role], top = out.placed + 1, counts[one.role] + 1, max(top, one.group)
		end
	end
	out.shown = out.edit and max(top, min(LM.GROUPS, ceil((m.e.m or LM.GROUPS * LM.SEATS) / LM.SEATS))) or top
	if not out.edit then return out end

	-- not placed: in the order of the sign-ups, then who does not know yet, then who does not count
	local function free(rows, list)
		for _, row in ipairs(rows) do
			if row.rec and not placed[row.char] and (list ~= "apart" or row.why == "level" or row.why == "rank") then
				local p = Card().Person(m, row, list)
				p.role, p.rec, p.free = row.role, row.rec, true
				p.sure = (row.rec.a == "c" or row.rec.a == "l") and not row.after and list ~= "apart" or nil
				p.icon = list == "apart" and "warning" or p.icon or V().ICONS[ANSWER_ICON[row.rec.a] or ""]
				p.token = p.icon == "warning" and "warn" or p.token
				out.free[#out.free + 1] = p
			end
		end
	end
	free(st.places, "places") free(st.reserve, "reserve") free(st.tentative, "tentative") free(st.apart, "apart")
	-- M32.11: said on Discord and not answered here: not a place and not an answer, but the organiser may place them (SPEC-30 §10.2)
	local told = {}
	for _, one in ipairs(m.discord or {}) do
		told[ns.RaidHelper.AccountKey(one.char)] = true
		if not placed[one.char] and not placed[ns.RaidHelper.AccountKey(one.char)] then
			local p = plain(one.char)
			local a = V().Answer({ rec = { a = one.answer } })
			p.role, p.free, p.discord, p.icon, p.token = one.role, true, one, a.icon, a.token
			p.text = L["EVT_DISCORD"]
			p.sure = (one.answer == "c" or one.answer == "l") or nil
			p.tip[2] = { text = L["EVT_DISCORD_NOW"]:format(a.text), token = "text-2" }
			out.free[#out.free + 1] = p
		end
	end

	for i, letter in ipairs(LETTERS) do
		local most = m.e.r and m.e.r[letter]
		out.roles[i] = { letter = letter, role = GE().ROLES[letter], n = counts[letter], max = most, short = most ~= nil and counts[letter] < most }
	end
	-- EVT-36: a role that is short, and who could fill it with the MS2 of the season
	for _, r in ipairs(out.roles) do
		if r.short and side.second then
			local people = {}
			local function look(list)
				for _, p in ipairs(list) do
					local own = side.second[ns.RaidHelper.AccountKey(p.char)]
					if own and own.ms2 == r.role and p.role ~= r.letter and not p.left then people[#people + 1] = p end
				end
			end
			look(out.groups[LM.RESERVE]) look(out.free)
			for g = 1, LM.GROUPS do look(out.groups[g]) end
			if #people > 0 then out.offers[#out.offers + 1] = { letter = r.letter, role = r.role, people = people } end
		end
	end
	-- EVT-37: who has not answered and is not away, and who is away that day
	local gone = {}
	for _, one in ipairs(side.away or {}) do
		gone[ns.RaidHelper.AccountKey(one.char)] = true
		if not placed[ns.RaidHelper.AccountKey(one.char)] then
			local p = plain(one.char)
			p.role, p.free, p.tip[2] = roleOf(one.char, p.classFile, side.second), true, { text = L["EVENTS_AWAY_NAME"]:format(V().Escape(p.name), ns.Dates.Ymd(one.day)), token = "text-2" }
			out.away[#out.away + 1] = p
		end
	end
	for _, one in ipairs(side.silent or {}) do
		local account = ns.RaidHelper.AccountKey(one.guid)
		if not placed[account] and not gone[account] and not told[account] then
			local p = plain(one.guid)
			p.role, p.free, p.tip[2] = roleOf(one.guid, p.classFile, side.second), true, { text = L["EVENTS_ANSWER_NONE"], token = "text-2" }
			out.silent[#out.silent + 1] = p
		end
	end
	return out
end

-- Looks at the season roster and at the absences: a piece at a time, because the page asks again at every change of the data. `done()` when it is ready.
function LM.Look(key, done)
	local e = GE():Event(key)
	if not e then return end
	local official = GE().Key(e.id).kind == "o"
	ns.Executor:Run("check", "guild events line-up", function(yield)
		local out = { second = ns.Composition.SeasonRoles() }
		yield()
		if official then   -- nobody was expected at a member's run
			local said = {}
			for char in pairs(GE():SignUps(key)) do said[#said + 1] = char end
			out.silent = ns.Composition:SeasonWithout(said, yield)
			yield()
		end
		out.away = {}
		for _, one in ipairs(ns.Absence and ns.Absence:Covering(e.s) or {}) do
			local member = ns.Roster:ByName(one.name)
			if member then out.away[#out.away + 1] = { char = member.guid, day = one.day } end
		end
		LM.side[key] = out
		if done then done() end
	end, { key = "schedule.lineup", instance = true })
end

---------------------------------------------------------------------------------------------------------------------
-- Moving players
---------------------------------------------------------------------------------------------------------------------
-- The event and what its name says, when this player may move somebody now: LM.Access without the places, which a single step does not need.
local function may(key)
	local e = GE():Event(key)
	if not e or not GE().CanEdit(key) or GE().ByFDCP(e) then return nil end
	local state = V().State(e)
	return state ~= "over" and state ~= "cancelled" and { key = key, x = GE().Key(e.id), e = e } or nil
end

local function at(list, char) for i, one in ipairs(list) do if one.char == char then return i end end return nil end
local function inGroup(list, group) local n = 0 for _, one in ipairs(list) do if one.group == group then n = n + 1 end end return n end

-- A new place for a character: the role it signed up with, else MS1 or the class; added by hand without an answer that says it comes (EVT-32).
local function placeOf(m, char)
	local rec = GE():SignUp(m.key, char)
	local coming = rec ~= nil and rec.a ~= "n" and rec.a ~= "w"
	local side = LM.side[m.key] or {}
	local said = ns.EventsRaidHelper and ns.EventsRaidHelper.Told(m.key)[char]   -- M32.11: the role it was written down with on Discord
	return { char = char, role = rec and rec.r or said and said.role or roleOf(char, select(2, V().Who(char)), side.second), hand = not coming }
end

-- Puts a character in a group. On somebody (`before`): in the reserve before them; in a group they change places, or, when the one who comes had no
-- place and there is a free seat, it takes that one.
function LM.Move(key, char, group, before)
	local m = may(key)
	if not m then return nil, "authority" end
	local list = LM.List(key)
	local i = at(list, char)
	if group == nil then
		if i then table.remove(list, i) end
		return step(key, list)
	end
	if group == LM.NOT_TAKEN and m.x.kind ~= "m" or group < 0 or group > LM.NOT_TAKEN then return nil, "lineup" end
	if not i then
		if not ns.Roster:Member(char) then return nil, "gone" end
		for _, one in ipairs(list) do if ns.Store:SameAccount(char, one.char) then return nil, "other", one.char end end
	end
	local seats = group >= 1 and group <= LM.GROUPS
	local j = before and before ~= char and at(list, before) or nil
	local one = i and list[i] or placeOf(m, char)
	if seats and (not i or one.group ~= group) and inGroup(list, group) >= LM.SEATS then
		if not j then return nil, "seats" end
		if i then list[i], list[j], list[j].group, one.group = list[j], one, one.group, group   -- they change places
		else list[j], one.group = one, group end                                               -- who sat there is not placed any more
		return step(key, list)
	end
	if seats and i and j then
		local other = list[j]
		list[i], list[j], other.group, one.group = other, one, one.group, group
		return step(key, list)
	end
	if i then
		if one.group == group and not j then return true end
		table.remove(list, i)
	end
	one.group = group
	j = j and at(list, before) or nil
	table.insert(list, not seats and j or #list + 1, one)
	return step(key, list)
end

function LM.SetRole(key, char, letter)
	if not may(key) then return nil, "authority" end
	local list = LM.List(key)
	local i = at(list, char)
	if not i or not GE().ROLES[letter] then return nil, "lineup" end
	list[i].role = letter
	return step(key, list)
end

function LM.Clear(key)
	if not may(key) then return nil, "authority" end
	return step(key, {})
end

-- The saved line-up again, also one that somebody saved meanwhile. It is a step like the others: Undo gives the draft back.
function LM.Restore(key)
	if not may(key) then return nil, "authority" end
	step(key, GE().Places((savedText(key)), isRun(key)) or {})
	forget(key)
	return true
end

function LM.Undo(key)
	local back = LM.undo[key]
	if not may(key) or not back or #back == 0 then return false end
	keep(key, table.remove(back))
	return true
end

-- EVT-35: who said that they come, in time, and is not placed gets a place by role; nobody who is placed is moved. The rule is Composition.PlanFill's (SPEC-14
-- §7.4) with the event's own numbers; inside a role who signed up first is taken first. Tanks and healers are spread over the groups.
function LM.Fill(key)
	local model = LM.Model(key)
	if not (model and model.edit) then return nil, "authority" end
	local list, need = {}, {}
	for _, r in ipairs(model.roles) do
		need[r.role] = r.max and max(0, r.max - r.n) or 0
		for _, p in ipairs(model.free) do if p.role == r.letter then list[#list + 1] = { guid = p.char, role = r.role, sure = p.sure } end end
	end
	local seats = LM.GROUPS * LM.SEATS
	local limit = min(model.limit or seats, seats)
	local plan = ns.Composition.PlanFill(list, need, { raid = model.placed, bench = #model.groups[LM.RESERVE] }, limit)
	if #plan.places == 0 then return nil, "nothing" end
	local places = LM.List(key)
	local n, same = {}, {}
	local top = ceil((model.placed + plan.raid) / LM.SEATS)
	for g = 1, LM.GROUPS do n[g], same[g] = 0, {} end
	for _, one in ipairs(places) do
		if n[one.group] then
			n[one.group], same[one.group][one.role], top = n[one.group] + 1, (same[one.group][one.role] or 0) + 1, max(top, one.group)
		end
	end
	local function seat(letter)
		local spread, best = letter == "t" or letter == "h", nil
		for g = 1, LM.GROUPS do
			if n[g] < LM.SEATS and (g <= top or not best) and (not best or spread and (same[g][letter] or 0) < (same[best][letter] or 0)) then best = g end
		end
		return best
	end
	for _, one in ipairs(plan.places) do
		local place = placeOf(model.m, one.guid)
		place.group = LM.RESERVE
		if one.where == "raid" then
			local g = seat(place.role) or LM.RESERVE
			place.group = g
			if n[g] then n[g], same[g][place.role] = n[g] + 1, (same[g][place.role] or 0) + 1 end
		end
		places[#places + 1] = place
	end
	step(key, places)
	return plan
end

---------------------------------------------------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------------------------------------------------
local TEXTS = { authority = "EVTF_ERR_AUTHORITY", source = "EVL_FDCP", over = "EVT_IS_OVER", cancelled = "EVT_IS_CANCELLED", missing = "EVT_GONE", roster = "EVT_LOADING",
	size = "EVL_ERR_SIZE", seats = "EVL_ERR_SEATS", gone = "EVT_W_GONE", nothing = "EVL_ERR_NOTHING", nobody = "EVL_NOBODY", newer = "EVL_NEWER" }
function LM.Text(why, char)
	if why == "other" then return L["EVL_ERR_OTHER"]:format(V().Escape((V().Who(char)))) end
	return L[TEXTS[why] or "EVT_ERR_OTHER"]
end

-- One save is one record (EVT-34). Somebody saved another line-up since this one was begun: the first time it says so and saves nothing; who saves again has
-- seen it. A refusal leaves the draft as it is.
function LM.Save(key)
	local text, seen = LM.Draft(key)
	if not may(key) then return { why = "authority", text = LM.Text("authority") } end
	if not text then return { why = "same", text = L["EVL_SAME"] } end
	local _, held = savedText(key)
	if seen ~= stampOf(held) then
		drafts(true)[key].seen = stampOf(held)
		return { why = "newer", text = LM.Text("newer") }
	end
	local rec, why = GE():SaveLineup(key, text, held and held.h or nil)
	if not rec then return { why = why, text = LM.Text(why) } end
	forget(key)
	LM.undo[key] = nil
	return { rec = rec }
end

---------------------------------------------------------------------------------------------------------------------
-- The field of the keyboard: "garrick 2", then Enter
---------------------------------------------------------------------------------------------------------------------
-- What the text means now: a name (its beginning is enough) and where: 1 to 8, 0 the reserve, 9 not taken, "-" out; without it the first group with a free
-- seat. `nth`: which of the names that begin so (Tab). First who is not placed, then who is, then every other member of the guild (added by hand, EVT-32).
-- Returns { person, group, out, text = what Enter does, count } or nil for an empty text; without `person` nobody has that name.
function LM.Command(model, text, nth)
	local name, where = (text or ""):match("^%s*(.-)%s*([%d%-]?)%s*$")
	if not name or name == "" then return nil end
	local wanted, found, seen = ns.Normalize.Fold(name), {}, {}
	local function add(p)
		if p.char and not seen[p.char] and ns.Normalize.Fold(p.name):sub(1, #wanted) == wanted then
			seen[p.char] = true
			found[#found + 1] = p
		end
	end
	for _, p in ipairs(model.free) do add(p) end
	for _, g in ipairs(LM.ORDER) do for _, p in ipairs(model.groups[g]) do add(p) end end
	local others = {}
	for _, member in ipairs(ns.Roster:Members()) do
		if member.guid and not seen[member.guid] and ns.Roster:Member(member.guid) and ns.Normalize.Fold(member.short or member.name):sub(1, #wanted) == wanted then
			others[#others + 1] = { char = member.guid, name = member.short or member.name, classFile = member.classFile, free = true, byHand = true }
		end
	end
	table.sort(others, function(a, b) return ns.Normalize.Less(a.name, b.name) end)
	for _, p in ipairs(others) do add(p) end
	if #found == 0 then return { text = L["EVL_NOBODY"], count = 0 } end
	local out = { person = found[((nth or 0) % #found) + 1], count = #found }
	out.out = where == "-"
	out.group = tonumber(where)
	if not out.group and not out.out then
		for g = 1, max(1, model.shown) do if #model.groups[g] < LM.SEATS then out.group = g break end end
		out.group = out.group or LM.RESERVE
	end
	out.text = ("%s: %s"):format(V().Escape(out.person.name), out.out and L["EVL_OUT"] or LM.GroupName(out.group))
	return out
end

function LM.GroupName(group)
	return group == LM.RESERVE and L["REVF_RESERVE"] or group == LM.NOT_TAKEN and L["REVF_NOTTAKEN"] or L["REVF_GROUP"]:format(group)
end

if ns.addon then ns.addon.ScheduleLineupModel = LM end
