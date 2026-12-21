-- AttendanceModel: what the officers' page Attendance says and does, without a frame (M32.8; SPEC-30 §7.1, §10.1; EVT-07, EVT-08, EVT-44, EVT-46, EVT-47,
-- EVT-53). Lua 5.1, tested offline. Only while the switch `schedule` is on, and only for officers.
--
-- The list of an evening has one row for each player (account): who signed up, who is in the line-up, who was found in the raid, who of the season is away
-- that day, who was added by hand, and who is in the attendance that was saved. Its state is, in this order: what this officer chose by hand; what is saved;
-- else what Accord PROPOSES. A proposal is never saved by itself (EVT-44), and a player for whom nothing is known has no state and is not in the record.
--
-- The proposal (SPEC-30 §7.1), with the raid read: in it and had said late: late; in it with a place: present; in it without: stood in; not in it and said
-- not coming, or withdrew, before the sign-ups closed, or away that day: excused; not in it with a place: did not come, marked "check this one". Without the
-- raid the line-up speaks: who had a place is present (late when that was the answer). An answer taken back after the closing excuses nobody and accuses
-- nobody: no state, and the mark. With FDCP as the source of an official raid the place is the one of FDCP's night, when FDCP gives it to this client; without
-- it nobody is said not to have come. FDCP keeps its own attendance for its credits: nothing here reads or changes it.
--
-- The DRAFT is what was not saved: { hand = { [account] = { char, state | false } }, raid, seen }. For this session only, never in the saved file.
--   AM.Model(key) -> { key, title, start, event, rec, rows, counts, missing, total, changed, newer, loading, raid, fdcp, places = who had a place } | nil
--   a row: { account, char, name, classFile, said, saidText, saidIcon, saidToken, note, place, placeText, had, inRaid, with, away, state, check, why, hand }
--   AM.Set(key, char, state, model?) (the same state again takes it away), AM.Read(key) -> { raid, found, placed, more } | nil, reason (changes nothing),
--   AM.Use(key, raid), AM.Restore(key), AM.Confirm(key) -> record | nil, reason, text      AM.Command(model, text, nth): the field of the keyboard
--   AM.Table(search) -> the rows of the table for each player      AM.ReadText(read), AM.Text(reason), AM.StateTip(state)
local ADDON_NAME, ns = ...
ns = ns or {}
local AM = {}
ns.AttendanceModel, ns.modules = AM, ns.modules or {}
ns.modules.AttendanceModel = AM

local L = ns.L
local type, ipairs, pairs, next, tostring, tonumber = type, ipairs, pairs, next, tostring, tonumber

-- The five states, in the order of the page and of the numbers of the field: the icon (docs/specs/ui-icons.md), the colour, the word.
AM.STATES = {
	{ id = "p", icon = "present", token = "ok", word = "EVA_PRESENT", tip = "EVA_PRESENT_TIP" },
	{ id = "l", icon = "late", token = "warn", word = "EVA_LATE", tip = "EVA_LATE_TIP" },
	{ id = "s", icon = "stood", token = "text-1", word = "EVA_STOOD", tip = "EVA_STOOD_TIP" },
	{ id = "e", icon = "excused", token = "text-1", word = "EVA_EXCUSED", tip = "EVA_EXCUSED_TIP" },
	{ id = "n", icon = "missing", token = "err", word = "EVA_MISSING", tip = "EVA_MISSING_TIP" },
}
AM.ICONS = { present = "check", late = "schedule", stood = "swap_horiz", excused = "event_busy", missing = "close" }
AM.BY = {}
for _, s in ipairs(AM.STATES) do AM.BY[s.id] = s end
AM.drafts = {}            -- key -> the draft
AM.AWAY = 30              -- seconds that the absences and the season of an evening are not looked at again

local function GE() return ns.GuildEvents end
local function EL() return ns.GuildEventLog end
local function V() return ns.ScheduleView end
local function accountOf(char) return ns.RaidHelper.AccountKey(char) end
local function escape(text) return V().Escape(text) end
local function stampOf(rec) return rec and ("%s:%s:%s"):format(tostring(rec.author), tostring(rec.time), tostring(rec.rev)) or "none" end

local function draftOf(key)
	local d = AM.drafts[key]
	if not d then
		d = { hand = {}, seen = stampOf(EL():Get(key)) }
		AM.drafts[key] = d
	end
	return d
end

-- Who is away on the day of the event: account -> the last day; and only who answered, or belongs to the season: the holidays of the others say nothing.
local side
local function awayOn(event)
	local t = ns.Compat.Now()
	if side and side.key == event.id and side.at == event.s and t - side.read < AM.AWAY then return side.away, side.season end
	side = { key = event.id, at = event.s, read = t, away = {}, season = ns.Composition.SeasonRoles() }
	for _, one in ipairs(ns.Absence and ns.Absence:Covering(event.s) or {}) do
		local member = ns.Roster:ByName(one.name)
		if member then side.away[accountOf(member.guid)] = { char = member.guid, day = one.day } end
	end
	return side.away, side.season
end

local WHY = { p = "EVA_WHY_PLACE", l = "EVA_WHY_LATE", s = "EVA_WHY_STOOD", e = "EVA_WHY_EXCUSED", n = "EVA_WHY_MISSING" }

-- What Accord proposes for a row: the state or nil, why (a text key), and true when the officer should look at it.
local function propose(r, m)
	local a = r.said and r.said.a
	local gone = a == "n" or a == "w"
	local intime = gone and m.closes ~= nil and (r.said.time or 0) < m.closes
	if m.raid then
		if r.inRaid then
			if a == "l" then return "l", WHY.l elseif r.had or m.blind and a and not gone then return "p", "EVA_WHY_RAID" end
			return "s", WHY.s
		end
		if intime or r.away then return "e", r.away and "EVA_WHY_AWAY" or WHY.e end
		if r.had then return "n", WHY.n, true end
	else
		if intime or r.away then return "e", r.away and "EVA_WHY_AWAY" or WHY.e end
		if r.had and not gone then return a == "l" and "l" or "p", a == "l" and WHY.l or WHY.p end
	end
	if gone then return nil, "EVA_WHY_TOOLATE", true end
	if m.blind and m.raid and (a == "c" or a == "l") then return nil, "EVA_WHY_BLIND", true end
	return nil
end

function AM.Model(key)
	if type(key) ~= "string" or not EL().CanSee() then return nil end
	local e, rec, d = GE():Event(key), EL():Get(key), AM.drafts[key]
	if not (e or rec) or e and (GE().Key(e.id).kind ~= "o" or e.st == "x") then return nil end
	local m = { key = key, title = e and e.n or rec.n, start = e and e.s or rec.s, event = e, rec = rec, rows = {}, counts = { p = 0, l = 0, s = 0, e = 0, n = 0 },
		missing = {}, total = 0, places = 0, raid = d and d.raid or nil, fdcp = GE().ByFDCP(e) }
	local rows = {}
	local function row(char)
		local account = accountOf(char)
		local r = rows[account]
		if not r then
			r = { account = account }
			rows[account] = r
		end
		return r
	end
	if e then
		local st = GE():Standing(key)
		if not st then m.loading = true return m end
		m.closes = st.closes
		local night = m.fdcp and ns.ScheduleLineupModel.Night(e) or nil
		m.blind = m.fdcp and night == nil   -- FDCP chose who plays, and does not say it here
		for char, one in pairs(st.rows) do
			if one.why ~= "gone" then
				local r = row(char)
				if one.rec and one.why ~= "other" then r.said, r.speaks = one.rec, char end
				if not m.fdcp and one.place then r.had, r.group, r.seat = true, one.group, char
				elseif not m.fdcp and one.wait then r.wait = one.wait end
				r.char = r.char and r.char < char and r.char or char
			end
		end
		for list, names in pairs(night and { raid = night.raid, bench = night.bench } or {}) do
			for _, name in ipairs(names) do
				local member = ns.Roster:ByName(name)
				if member then
					local r = row(member.guid)
					if list == "raid" then r.had, r.seat = true, member.guid else r.bench = true end
					r.char = r.char or member.guid
				end
			end
		end
		for _, r in pairs(rows) do r.char = r.seat or r.speaks or r.char end
		local away, season = awayOn(e)
		for account, one in pairs(away) do
			if rows[account] or season[account] then
				local r = row(one.char)
				r.away, r.char = one.day, r.char or one.char
			end
		end
		for guid in pairs(m.raid and m.raid.chars or {}) do
			local r = row(guid)
			r.inRaid, r.char = true, r.char or guid
			if r.char ~= guid and not (r.with and r.with < guid) then r.with = guid end
			if r.char == guid then r.exact = true end
		end
	end
	for _, one in ipairs(rec and EL().Places(rec.p) or {}) do
		local r = row(one.char)
		if not r.saved then r.saved, r.char = one.state, one.char end   -- the character that is written stays, or the same attendance would be another text
	end
	for account, one in pairs(d and d.hand or {}) do
		local r = rows[account] or row(one.char)
		r.char = r.char or one.char
		r.hand = one
	end

	local states = {}
	for _, r in pairs(rows) do
		if r.exact then r.with = nil end
		r.name, r.classFile = V().Who(r.char)
		if r.had then m.places = m.places + 1 end
		local state, why, check = nil, nil, nil
		if e and (not rec or m.raid) then state, why, check = propose(r, m) end
		if state == nil and r.saved then state, why, check = r.saved, nil, nil end
		if r.hand then state, why, check = r.hand.state or nil, nil, nil end
		r.state, r.why, r.check = state, why and L[why] or nil, check
		local a = r.said and V().Answer({ rec = r.said, place = true, left = true })   -- the words of the card, for the answer alone
		r.saidText, r.saidIcon, r.saidToken = a and a.text or L[e and "EVENTS_ANSWER_NONE" or "EVA_UNKNOWN"], a and a.icon, a and a.token or "text-3"
		r.note = r.said and r.said.n or nil
		if not e then r.placeText = "" elseif m.blind then r.placeText = "FDCP"
		elseif r.had then r.placeText = r.group and L["REVF_GROUP"]:format(r.group) or L[m.fdcp and "EVL_IN_RAID" or "EVA_PLACE"]
		elseif r.wait or r.bench then r.placeText = L["EVT_RESERVE"] else r.placeText = L["EVL_NOT_PLACED"] end
		m.rows[#m.rows + 1] = r
		if state then
			states[r.char] = state
			m.counts[state], m.total = m.counts[state] + 1, m.total + 1
			if state == "n" then m.missing[#m.missing + 1] = r end
		end
	end
	local function byName(a, b)
		if a.name ~= b.name then return ns.Normalize.Less(a.name, b.name) end
		return a.char < b.char
	end
	table.sort(m.rows, byName)
	table.sort(m.missing, byName)
	m.states, m.text = states, EL().TextOf(states)
	-- compared as this addon would write it: another order of the names is no change
	local was = {}
	for _, one in ipairs(rec and EL().Places(rec.p) or {}) do was[one.char] = one.state end
	m.changed = d ~= nil and m.text ~= EL().TextOf(was)
	m.newer = d ~= nil and d.seen ~= stampOf(rec)
	m.ready = m.text ~= "" and (rec == nil or m.changed)
	return m
end

function AM.Forget() AM.drafts, side = {}, nil end

---------------------------------------------------------------------------------------------------------------------
-- What the officer does
---------------------------------------------------------------------------------------------------------------------
-- A state for a player, by any of their characters; the state it has already is taken away: then the player is not in the attendance.
-- `m`: the model that the page shows now, so that a click does not make it twice.
function AM.Set(key, char, state, m)
	m = m or AM.Model(key)
	if not m or m.loading or not AM.BY[state] then return false end
	local account, now = accountOf(char), nil
	for _, r in ipairs(m.rows) do if r.account == account then now, char = r.state, r.char end end
	draftOf(key).hand[account] = { char = char, state = now ~= state and state or false }
	return true
end

-- One look at the raid group (EVT-07), and what it says of this evening. Nothing is changed: the page asks first (EVT-47).
function AM.Read(key)
	local m = AM.Model(key)
	if not m or m.loading then return nil, "roster" end
	if not m.event then return nil, "missing" end
	local raid, why = EL().ReadRaid()
	if not raid then return nil, why end
	local here, found, more = {}, 0, 0
	for guid in pairs(raid.chars) do here[accountOf(guid)] = true end
	for _, r in ipairs(m.rows) do
		if r.had and here[r.account] then found, here[r.account] = found + 1, nil end
	end
	for _ in pairs(here) do more = more + 1 end
	return { raid = raid, found = found, placed = m.places, more = more, blind = m.blind }
end

function AM.ReadText(read)
	local out = { read.blind and L["EVA_READ_BLIND"]:format(read.more) or L["EVA_READ_FOUND"]:format(read.found, read.placed, read.more) }
	if read.raid.others > 0 then out[#out + 1] = L["EVA_READ_OTHERS"]:format(read.raid.others) end
	if read.raid.unread > 0 then out[#out + 1] = L["EVA_READ_HIDDEN"]:format(read.raid.unread) end
	out[#out + 1] = L["EVA_READ_KEEPS"]
	return table.concat(out, "\n")
end

-- The officer said yes: the proposals are made again with it. What was chosen by hand stays.
function AM.Use(key, raid) draftOf(key).raid = raid end

function AM.Restore(key) AM.drafts[key] = nil end

local TEXTS = { noraid = "EVA_ERR_NORAID", authority = "EVA_ERR_AUTHORITY", roster = "EVT_LOADING", missing = "EVT_GONE", cancelled = "EVT_IS_CANCELLED", early = "EVA_ERR_EARLY",
	nobody = "EVA_ERR_NOBODY", newer = "EVA_NEWER", same = "EVL_SAME", size = "EVL_ERR_SIZE" }
function AM.Text(why) return L[TEXTS[why] or "EVT_ERR_OTHER"] end

-- One record. Somebody confirmed another one since this one was begun: the first time it says so and saves nothing; who confirms again has seen it.
function AM.Confirm(key)
	local m = AM.Model(key)
	if not m then return nil, "missing", AM.Text("missing") end
	if m.loading then return nil, "roster", AM.Text("roster") end
	if m.text == "" then return nil, "nobody", AM.Text("nobody") end
	if m.newer then
		AM.drafts[key].seen = stampOf(m.rec)
		return nil, "newer", AM.Text("newer")
	end
	if not m.ready then return nil, "same", AM.Text("same") end
	local rec, why = EL():Confirm(key, m.states)
	if not rec then return nil, why, AM.Text(why) end
	AM.drafts[key] = nil
	return rec
end

function AM.StateTip(id)
	local s = AM.BY[id]
	return { L[s.word], { text = L[s.tip], token = "text-2" } }
end

-- The field of the keyboard: "garrick 2", then Enter. 1 to 5 the states in their order, 0 or - none; without a number present. The beginning of a name is
-- enough; `nth`: which of them (Tab). First who is in the list, then every other member of the guild. { person, state | nil, count, text }, or nil without a text.
function AM.Command(m, text, nth)
	local name, what = (text or ""):match("^%s*(.-)%s*([%d%-]?)%s*$")
	if not (m and name) or name == "" then return nil end
	local wanted, found, seen = ns.Normalize.Fold(name), {}, {}
	local function begins(n) return ns.Normalize.Fold(n):sub(1, #wanted) == wanted end
	for _, r in ipairs(m.rows) do
		seen[r.account] = true
		if begins(r.name) then found[#found + 1] = r end
	end
	local others = {}
	for _, member in ipairs(ns.Roster:Members()) do
		if member.guid and begins(member.short or member.name) and ns.Roster:Member(member.guid) and not seen[accountOf(member.guid)] then
			others[#others + 1] = { char = member.guid, name = member.short or member.name, classFile = member.classFile, account = accountOf(member.guid) }
		end
	end
	table.sort(others, function(a, b) return ns.Normalize.Less(a.name, b.name) end)
	for _, o in ipairs(others) do found[#found + 1] = o end
	if #found == 0 then return { text = L["EVL_NOBODY"], count = 0 } end
	local out = { person = found[((nth or 0) % #found) + 1], count = #found }
	local n = what == "" and 1 or tonumber(what) or 0
	local state = AM.STATES[n]
	if n > #AM.STATES then return { person = nil, text = L["EVA_FIELD_HINT"], count = 0 } end
	out.state = state and state.id
	out.text = ("%s: %s"):format(escape(out.person.name), state and L[state.word] .. V().SEP .. L[state.tip] or L["EVA_NONE"])
	return out
end

-- What the field does: the state that was written, also when the player has it already.
function AM.Do(key, command)
	local d = draftOf(key)
	d.hand[command.person.account] = { char = command.person.char, state = command.state or false }
end

---------------------------------------------------------------------------------------------------------------------
-- The table for each player (EVT-46)
---------------------------------------------------------------------------------------------------------------------
function AM.Table(search)
	local out, needle = {}, ns.Normalize.Fold(search or "")
	for _, p in ipairs(EL():Players()) do
		p.name, p.classFile = V().Who(p.char)
		if needle == "" or ns.Normalize.Fold(p.name):find(needle, 1, true) then out[#out + 1] = p end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return ns.Normalize.Less(a.name, b.name) end
		return a.char < b.char
	end)
	return out
end

if ns.addon then
	ns.addon.AttendanceModel = AM
	if ns.Bus then
		for _, event in ipairs({ "OFFICER_PURGED", "GUILD_CHANGED" }) do ns.Bus:On(event, AM.Forget) end
		ns.Bus:On("ROLE_CHANGED", function() if not EL().CanSee() then AM.Forget() end end)
	end
end
