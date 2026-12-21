-- The officers' page Attendance (M32.8; SPEC-30 §7.1, §8, §9.1, §9.3, §9.5, §9.6, §10.1; EVT-07, EVT-08, EVT-16, EVT-44 to EVT-47, EVT-53): the evenings to confirm,
-- what Accord proposes with the raid read and without, the five icons, the menu of nothing but icons, the keyboard, one record for a confirm and none before,
-- the changes afterwards, two officers, the table for each player and its export, the button of the card, the state of the list, the row of the Action Center,
-- FDCP as the source, the narrow panel, who sees none of it, and nothing at all with the switch off. The records and the channel: test_events_log.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function EL() return AzerothAccord.GuildEventLog end
local function AM() return AzerothAccord.AttendanceModel end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.AttendanceView end
local function O() return AzerothAccord.OfficersView end
local function Shell() return AzerothAccord.Shell end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ANN, DAN, FAY, GUS, HAL, IVY = "Player-1-00000A0A", "Player-1-00000D0D", "Player-1-00000F0F", "Player-1-00000606", "Player-1-00000707", "Player-1-00000808"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ANN] = "Ann", [DAN] = "Dan", [FAY] = "Fay", [GUS] = "Gus", [HAL] = "Hal", [IVY] = "Ivy" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		if opts.narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 60, class = "WARRIOR", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 60, class = "PRIEST", online = true },
			{ name = "Fay", rank = 3, guid = FAY, level = 60, class = "HUNTER" },
			{ name = "Gus", rank = 3, guid = GUS, level = 60, class = "WARRIOR" },
			{ name = "Hal", rank = 3, guid = HAL, level = 60, class = "PALADIN" },
			{ name = "Ivy", rank = 3, guid = IVY, level = 60, class = "DRUID" },
		} }
	end
end

local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function accept(rec, set)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(set or SET, rec, { sender = NAME[rec.author], dist = set and "OFFICER" or "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
-- An official event that began `ago` hours ago and lasts three; it was written three days before.
local function come(ago, more, kind)
	count = count + 1
	local s = math.floor((A().Calendar.RealmNow() - ago * HOUR) / 60) * 60
	local key = ("%s%d:%s:%d"):format(kind or "o", math.floor(s / DAY), OFF, count)
	accept(with({ id = "E:" .. key, author = OFF, n = "Molten Core", c = "raid", i = 409, l = 180, m = 10, s = s, time = GetServerTime() - 3 * DAY }, more))
	return key
end
local function sign(char, key, more)
	return accept(with({ id = "S:" .. char .. ":" .. key, author = char, a = "c", s = 1, r = "r", p = GetServerTime() - 2 * DAY, t = GE():Event(key).s, time = GetServerTime() - 2 * DAY }, more))
end
-- Ann, Dan and Eve have a place in group 1, Bob is on the reserve and said late, Fay does not know, Gus said no in time, Hal said no after the closing.
local function evening(ago, more)
	local key = come(ago or 5, more)
	sign(ANN, key) sign(DAN, key) sign(EVE, key) sign(BOB, key, { a = "l" })
	sign(FAY, key, { a = "t", p = "nil" }) sign(GUS, key, { a = "n", p = "nil" })
	sign(HAL, key, { a = "w", p = "nil", time = GetServerTime() - HOUR })
	accept({ id = "L:" .. key, author = OFF, p = "1t1-00000A0A 1h1-00000D0D 1m1-00000E0E 0r1-00000B0B", time = GetServerTime() - DAY })
	return key
end
local function raid(...)
	local members = {}
	for i, guid in ipairs({ ... }) do members[i] = { name = NAME[guid] or guid, guid = guid, inGuild = NAME[guid] ~= nil } end
	Mock.group.Set{ raid = true, members = members }
end
local function absent(guid)
	local t = GetServerTime()
	accept({ id = guid .. ":off", author = OFF, char = guid, from = A().Timeline.DayOf(t - 3 * DAY), ["until"] = A().Timeline.DayOf(t + 5 * DAY), time = t - 3 * DAY }, "absence")
end

local function settle() Mock.Advance(2) end
local function size(w, h) local f = V().holder f:SetWidth(w) f:SetHeight(h or 560) Mock.RunScript(f, "OnSizeChanged") settle() end
local function open(key, w)
	truthy(V():Open(key))
	size(w or 1000)
	return V().holder
end
local function said(fs) return fs:GetText() or "" end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function lacks(whole, part) falsy((whole or ""):find(part, 1, true), tostring(whole)) end
-- "Ann p, Bob l, ..." of the list, by name; a row without a state is "-", one that Accord asks to check has "?".
local function states(key)
	local out = {}
	for i, r in ipairs(AM().Model(key).rows) do out[i] = r.name .. " " .. (r.state or "-") .. (r.check and "?" or "") end
	return table.concat(out, ", ")
end
local function tipText()   -- the addon's own tooltip, as it is on the screen
	local out = {}
	for _, l in ipairs(AzerothAccordTooltip and AzerothAccordTooltip:IsShown() and AzerothAccordTooltip.lines or {}) do if l:IsShown() then out[#out + 1] = l:GetText() end end
	return table.concat(out, " | ")
end
local function rowOf(name)
	for _, r in ipairs(V().holder.table.rows) do if r:IsShown() and r.data and r.data.name == name then return r end end
	return nil
end
local function chosen(name)
	local out = {}
	for _, b in ipairs(rowOf(name).states) do if b.on:IsShown() then out[#out + 1] = b.state.id end end
	return table.concat(out)
end
local function puts(fn)
	local put, n = S().Put, 0
	S().Put = function(...) n = n + 1 return put(...) end
	fn()
	S().Put = put
	return n
end
local function command(text) local f = V().holder.field f.edit:SetFocus() Mock.TypeInto(f.edit, text) end
local function enter() Mock.RunScript(V().holder.field.edit, "OnEnterPressed") end
local function hasPage() for _, p in ipairs(Shell():PageList("officers")) do if p.key == "officers:attendance" then return true end end return false end
local function actions()
	local out = {}
	for _, r in ipairs(A().GuildEventNotices:ActionRows(GetServerTime())) do out[#out + 1] = r.title end
	return table.concat(out, " | ")
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no page, no record, no row, no write", function()
		truthy(Shell():OpenView("officers"))
		falsy(hasPage()) falsy(EL().CanSee()) falsy(S().IsActive("eventlog"))
		eq(V():Open("o20600:" .. OFF .. ":1"), false) isNil(V().holder) falsy(O():OpenPage("attendance"))
		isNil(AM().Model("o20600:" .. OFF .. ":1")) eq(#EL():Evenings(), 0) eq(#EL():Players(), 0) eq(actions(), "")
		eq(puts(function() eq(select(2, EL():Confirm("o20600:" .. OFF .. ":1", { [ANN] = "p" })), "off") end), 0)
		isNil(S():Put("eventlog", "A:o20600:" .. OFF .. ":1", { n = "x", s = 1, p = "p1-0A" }))
	end)
end)

describe("who sees it (EVT-45, §8)", function()
	describe("a raid leader of a chosen rank, who is no officer for the game", function()
		before_boot(setup{ rank = 2 })
		it("makes official events and finds no page, no button, no state and no row of the attendance", function()
			accept({ id = "events", author = OFF, ranks = { { i = 2, n = "Raid lead" } } }, "guildcfg")
			truthy(GE().CanOfficial())
			local key = evening()
			falsy(EL().CanSee()) falsy(hasPage()) eq(V():Open(key), false) isNil(AM().Model(key))
			eq(select(2, EL():Confirm(key, { [ANN] = "p" })), "authority") eq(select(2, EL().ReadRaid()), "authority")
			truthy(A().ScheduleView:Open(key)) settle()
			falsy(A().ScheduleCard.frame.attendance:IsShown())
			eq(A().ScheduleView.StateShown(key, "over"), "over") lacks(actions(), "attendance")
		end)
	end)

	describe("a member", function()
		before_boot(setup{ rank = 3 })
		it("finds nothing of it either, and a record that somebody sends is refused", function()
			local key = evening()
			falsy(EL().CanSee()) falsy(hasPage())
			local rec = { id = "A:" .. key, author = OFF, rev = 1, time = GetServerTime(), n = "Molten Core", s = GE():Event(key).s, p = "p1-00000A0A" }
			for _, dist in ipairs({ "GUILD", "WHISPER", "OFFICER" }) do falsy(S():Accept("eventlog", rec, { sender = "Officer", dist = dist }), dist) end
			eq(S():Count("eventlog"), 0)
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the evenings (EVT-16)", function()
	before_boot(setup())

	it("over and not confirmed first, then what is on now, then the confirmed ones; no run, no cancelled one, nothing that is still to come", function()
		local old, last, on = come(30, { n = "Old" }), come(5, { n = "Last" }), come(1, { n = "On" })
		local done = come(50, { n = "Done" })
		come(6, { n = "Run", of = "nil" }, "m") come(7, { n = "Off", st = "x" }) come(-5, { n = "Later" })
		truthy(EL():Confirm(done, { [ANN] = "p" }))
		local out = {}
		for i, x in ipairs(EL():Evenings()) do out[i] = x.title end
		eq(table.concat(out, " "), "Last Old On Done")
		eq(EL():ToConfirm(last), true) eq(EL():ToConfirm(old), true) eq(EL():ToConfirm(on), false, "still on") eq(EL():ToConfirm(done), false)
		local f = open()
		eq(V().key, last, "the first one") eq(f.badge.label:GetText(), "Not confirmed yet")
		V():Choose(done) eq(f.badge.label:GetText(), "Confirmed")
		V():Choose(on) eq(f.badge.label:GetText(), "Started")
	end)

	it("the event of the page stays the one that was opened when another one ends meanwhile", function()
		local first = come(5)
		open()
		eq(V().key, first)
		come(4) settle()
		eq(V().key, first)
	end)

	it("the state in Schedule, the button on the card and the row of the Action Center, until it is confirmed", function()
		local key = evening()
		local SV = A().ScheduleView
		truthy(SV:Open()) SV:SetTime("past") settle()
		eq(SV.All()[1].state, "confirm")
		contains(actions(), "Confirm the attendance: Molten Core")
		SV:ShowEvent(key) settle()
		local card = A().ScheduleCard.frame
		truthy(card.attendance:IsShown()) eq(card.info.state.label:GetText(), "Attendance to confirm")
		card.attendance:Click() settle()
		eq(Shell().selected, "officers") eq(O().pageId, "attendance") eq(V().key, key)
		truthy(EL():Confirm(key, { [ANN] = "p" }))
		eq(SV.All()[1].state, "over") lacks(actions(), "attendance")
		local row
		come(5, { n = "Next" })
		for _, r in ipairs(A().GuildEventNotices:ActionRows(GetServerTime())) do row = r end
		row.open() settle()
		eq(V().model.title, "Next")
	end)

	it("no button on a run, nor before the start", function()
		local SV, Card = A().ScheduleView, A().ScheduleCard
		for _, key in ipairs({ come(5, nil, "m"), come(-5) }) do
			truthy(SV:Open(key)) settle()
			falsy(Card.frame.attendance:IsShown())
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("what Accord proposes (§7.1, EVT-08)", function()
	before_boot(setup())

	it("without the raid the line-up prepares it: who had a place is present; nobody is said not to have come", function()
		local key = evening()
		eq(states(key), "Ann p, Bob -, Dan p, Eve p, Fay -, Gus e, Hal -?")
	end)

	it("with the raid: present, late, stood in, excused, did not come (check this one)", function()
		local key = evening()
		raid(ANN, DAN, BOB, FAY, IVY)                   -- and this officer
		local read = AM().Read(key)
		eq(read.found, 2) eq(read.placed, 3) eq(read.more, 4, "Bob, Fay, Ivy and the officer")
		eq(states(key), "Ann p, Bob -, Dan p, Eve p, Fay -, Gus e, Hal -?", "looking changes nothing")
		AM().Use(key, read.raid)
		local me = A().Compat.Player.Name()
		eq(states(key):gsub(", " .. me .. " s", ""), "Ann p, Bob l, Dan p, Eve n?, Fay s, Gus e, Hal -?, Ivy s")
		contains(states(key), me .. " s")
	end)

	it("late in the line-up is late; an answer taken back in time and a declared absence excuse; too late excuses nobody", function()
		local key = come(5)
		sign(ANN, key, { a = "l" }) sign(DAN, key, { a = "w", p = "nil" }) sign(EVE, key) sign(FAY, key)
		accept({ id = "L:" .. key, author = OFF, p = "1t1-00000A0A 1h1-00000D0D 1m1-00000E0E 1r1-00000F0F", time = GetServerTime() - DAY })
		absent(EVE)
		sign(FAY, key, { a = "w", p = "nil", rev = 2, time = GetServerTime() - HOUR })
		eq(states(key), "Ann l, Dan e, Eve e, Fay -?")
		raid(IVY)
		AM().Use(key, AM().Read(key).raid)
		contains(states(key), "Ann n?, Dan e, Eve e, Fay n?")
		raid(EVE)
		AM().Use(key, AM().Read(key).raid)
		contains(states(key), "Eve p", "who is there is there")
	end)

	it("a player who comes with another character is one row, with the character that had the place", function()
		local key = evening()
		for _, char in ipairs({ ANN, IVY }) do
			accept({ id = char, author = char, token = "TOKENOFONEPLAYER", chars = { { guid = ANN, name = "Ann", level = 60 }, { guid = IVY, name = "Ivy", level = 60 } } }, "accounts")
		end
		settle()
		truthy(S():SameAccount(ANN, IVY))
		raid(IVY, DAN)
		local read = AM().Read(key)
		eq(read.found, 2)
		AM().Use(key, read.raid)
		contains(states(key), "Ann p") lacks(states(key), "Ivy")
		for _, r in ipairs(AM().Model(key).rows) do if r.name == "Ann" then eq(r.with, IVY) end end
	end)

	it("who is away and belongs to the season is excused also without an answer; the holidays of the others say nothing", function()
		local key = come(5)
		sign(ANN, key)
		absent(EVE) absent(DAN)
		local real = A().Composition.SeasonRoles
		A().Composition.SeasonRoles = function() return { [EVE] = { ms1 = "melee" } } end
		eq(states(key), "Ann p, Eve e")
		A().Composition.SeasonRoles = real
	end)

	it("no raid group, players of other guilds, hidden names", function()
		local key = evening()
		eq(select(2, AM().Read(key)), "noraid")
		Mock.group.Set{ raid = false, members = { { name = "Ann", guid = ANN, inGuild = true } } }
		eq(select(2, AM().Read(key)), "noraid", "a party is not a raid")
		raid(ANN, "Stranger", "Eve-OtherRealm")
		local read = AM().Read(key)
		eq(read.found, 1) eq(read.raid.others, 2, "Eve of another realm is not the guild's Eve")
		contains(AM().ReadText(read), "Players with a place found in your raid: 1 of 3. Others of the guild in it: 1.") contains(AM().ReadText(read), "Not of the guild, left out: 2.")
		Mock.group.secretGUIDs = true
		read = AM().Read(key)
		eq(read.found, 0) eq(read.raid.unread, 3) contains(AM().ReadText(read), "Names that the game does not show now: 3.")
		Mock.group.secretGUIDs = false
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page (EVT-07, EVT-44, EVT-47, EVT-53)", function()
	before_boot(setup())

	it("five icons for each row with their tooltip, the chosen one filled; the card beside has the same icons, their names and the count", function()
		local key = evening()
		local f = open(key)
		eq(chosen("Ann"), "p") eq(chosen("Gus"), "e") eq(chosen("Fay"), "")
		local row = rowOf("Ann")
		eq(#row.states, 5)
		for i, b in ipairs(row.states) do
			isNil(b.label, "an icon, never a word")
			Mock.RunScript(b, "OnEnter")
			contains(tipText(), ({ "Present", "Late", "Stood in", "Excused", "Did not come" })[i]) contains(tipText(), ({ "Was in the raid.", "came later", "without having a place", "Said it in time", "Had a place" })[i])
			Mock.RunScript(b, "OnLeave")
		end
		truthy(f.side:IsShown())
		local legend = {}
		for _, h in ipairs(f.side.lines) do legend[#legend + 1] = said(h.text) .. " " .. said(h.n) end
		eq(table.concat(legend, ", "), "Present 3, Late 0, Stood in 0, Excused 1, Did not come 0")
		row.states[5]:Click()
		eq(chosen("Ann"), "n") contains(said(f.side.names), "Ann") contains(said(f.say), "Not saved")
		rowOf("Ann").states[5]:Click()
		eq(chosen("Ann"), "", "the same icon again: not in the attendance")
		f.restore:Click()
		eq(chosen("Ann"), "p") falsy(f.restore:IsEnabled())
	end)

	it("reading the raid says what it found first; a no changes nothing, a yes prepares the list again and keeps what was chosen by hand", function()
		local key = evening()
		local f = open(key)
		rowOf("Fay").states[4]:Click()
		raid(ANN, DAN)
		local D, looked = A().ScheduleDialogs, 0
		local real = GetRaidRosterInfo
		GetRaidRosterInfo = function(...) looked = looked + 1 return real(...) end
		f.read:Click()
		eq(looked, 3, "one look: each place of the raid once")
		contains(said(D.askDialog.text), "Players with a place found in your raid: 2 of 3.")
		D:Dismiss() settle()
		eq(chosen("Eve"), "p")
		f.read:Click() truthy(D:Confirm()) settle()
		eq(chosen("Eve"), "n") truthy(rowOf("Eve").data.check) eq(chosen("Fay"), "e", "by hand") eq(rowOf("Ann").data.inRaid, true)
		local tip = {}
		for i, l in ipairs(V().Tip(rowOf("Eve").data)) do tip[i] = type(l) == "table" and l.text or l end
		contains(table.concat(tip, " | "), "Check this one.") contains(table.concat(tip, " | "), "Had a place, not found in the raid.")
		looked = 0
		Mock.Advance(120) V():Choose(key)
		eq(looked, 0, "never by itself")
		GetRaidRosterInfo = real
	end)

	it("without a raid group the button says why", function()
		local f = open(evening())
		f.read:Click()
		contains(said(f.say), "You are not in a raid group.")
	end)

	it("nothing is saved before Confirm, and a confirm is one record", function()
		local key = evening()
		local f
		eq(puts(function()
			f = open(key)
			rowOf("Bob").states[2]:Click() raid(ANN) f.read:Click() A().ScheduleDialogs:Confirm() settle() f.restore:Click() settle()
			rowOf("Bob").states[2]:Click()
		end), 0)
		eq(puts(function() f.confirm:Click() settle() end), 1)
		local rec = EL():Get(key)
		eq(rec.p, "e1-00000606 p1-00000A0A l1-00000B0B p1-00000D0D p1-00000E0E") eq(rec.n, "Molten Core") eq(rec.s, GE():Event(key).s) eq(rec.author, ME)
		contains(said(f.say), "Attendance confirmed.") eq(f.badge.label:GetText(), "Confirmed") falsy(f.confirm:IsEnabled(), "nothing has changed")
		eq(V().key, key, "it is not the first of the list any more")
	end)

	it("EVT-44: it is changed later, also when the event is gone after ten days, with the name of who changed it last", function()
		local key = evening()
		accept({ id = "A:" .. key, author = OFF, n = "Molten Core", s = GE():Event(key).s, p = "p1-00000A0A n1-00000D0D", time = GetServerTime() - HOUR }, "eventlog")
		local f = open(key)
		contains(said(f.say), "Confirmed by Officer")
		eq(states(key), "Ann p, Bob -, Dan n, Eve -, Fay -, Gus -, Hal -", "what is saved, and no proposal beside it")
		eq(rowOf("Dan").data.placeText, "Group 1")
		rowOf("Dan").states[4]:Click() f.confirm:Click() settle()
		eq(EL():Get(key).p, "p1-00000A0A e1-00000D0D") eq(EL():Get(key).author, ME) eq(EL():Get(key).rev, 2)
		-- its event is not kept any more
		local event = GE().Event
		GE().Event = function(self, k) if k == key then return nil end return event(self, k) end
		eq(states(key), "Ann p, Dan e")
		open(key)
		falsy(f.read:IsShown()) eq(rowOf("Dan").data.placeText, "")
		rowOf("Dan").states[1]:Click() f.confirm:Click() settle()
		eq(EL():Get(key).p, "p1-00000A0A p1-00000D0D") eq(EL():Get(key).n, "Molten Core")
		GE().Event = event
	end)

	it("somebody else confirmed it meanwhile: the first press says so, the second one saves", function()
		local key = evening()
		local f = open(key)
		rowOf("Fay").states[1]:Click()
		accept({ id = "A:" .. key, author = OFF, n = "Molten Core", s = GE():Event(key).s, p = "p1-00000A0A" }, "eventlog")
		settle()
		contains(said(f.say), "Another officer confirmed this attendance meanwhile.")
		eq(puts(function() f.confirm:Click() settle() end), 0) eq(chosen("Fay"), "p", "what was written stays")
		eq(puts(function() f.confirm:Click() settle() end), 1) eq(EL():Get(key).p, "p1-00000A0A p1-00000F0F")
	end)

	it("under 840 points the card beside gives its room to the table", function()
		local f = open(evening(), 1000)
		truthy(f.side:IsShown()) eq(#f.table.columns, 5)
		size(800) falsy(f.side:IsShown()) eq(#f.table.columns, 3)
		size(900) truthy(f.side:IsShown()) eq(#f.table.columns, 5)
	end)

	it("the search of the page, a click on a name opens the card, and an empty page says why", function()
		local f = open()
		contains(said(f.table.empty), "No official event has started yet") falsy(f.confirm:IsShown())
		local key = evening()
		settle()
		O():OnSearch("ev") eq(#V().rows, 1) eq(V().rows[1].name, "Eve") O():OnSearch("")
		rowOf("Eve"):Click()
		truthy(A().MemberCard:IsShown())
		eq(V().key, key)
	end)

	it("nothing runs while it is closed, and looking sends nothing", function()
		evening()
		open()
		Shell():Select("roster")
		local n, model = 0, AM().Model
		AM().Model = function(...) n = n + 1 return model(...) end
		come(4) Mock.Advance(120)
		eq(n, 0)
		AM().Model = model
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the keyboard (EVT-53)", function()
	before_boot(setup())

	it("the beginning of a name and 1 to 5, then Enter; the words of the state are beside it before; 0 takes it away; Shift+Enter confirms", function()
		local key = evening()
		local f = open(key)
		contains(said(f.suggest), "Write a name and a number from 0 to 5")
		command("ev 5")
		contains(said(f.suggest), "Eve: Did not come") contains(said(f.suggest), "Had a place and was not in the raid.") truthy(rowOf("Eve").selection:IsShown(), "the row is marked")
		enter() eq(chosen("Eve"), "n") eq(f.field:GetText(), "") truthy(f.field.edit:HasFocus(), "the next name follows")
		for i, id in ipairs({ "p", "l", "s", "e", "n" }) do command("eve " .. i) enter() eq(chosen("Eve"), id) end
		command("eve 5") enter() eq(chosen("Eve"), "n", "it sets, it does not switch")
		command("eve 0") contains(said(f.suggest), "Not in the attendance") enter() eq(chosen("Eve"), "")
		command("fay") enter() eq(chosen("Fay"), "p", "without a number: present")
		command("nobody 1") contains(said(f.suggest), "No member has this name.") enter() contains(said(f.say), "No member has this name.")
		command("eve 7") enter() eq(chosen("Eve"), "")
		command("")
		Mock.world.shift = true enter() Mock.world.shift = false
		eq(EL():Get(key).p, "e1-00000606 p1-00000A0A p1-00000D0D p1-00000F0F")
	end)

	it("EVT-32: a member who has no answer and was not read is added by name; Tab goes to the next one that begins the same", function()
		local key = come(5)
		sign(ANN, key)
		local f = open(key)
		command("ivy 3") enter()
		eq(states(key), "Ann p, Ivy s")
		Mock.guild.Set{ name = "Accord", myRank = 1, ranks = RANKS, members = { { name = "Ann", rank = 3, guid = ANN }, { name = "Anne", rank = 3, guid = DAN }, { name = "Ivy", rank = 3, guid = IVY } } }
		settle()
		command("an 2")
		contains(said(f.suggest), "Ann: Late") contains(said(f.suggest), "Tab: 1 more")
		Mock.RunScript(f.field.edit, "OnTabPressed")
		contains(said(f.suggest), "Anne: Late")
		enter() contains(states(key), "Anne l")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the table for each player (EVT-46) and the exports", function()
	before_boot(setup())

	local function three()
		local keys = {}
		for i, p in ipairs({ "p1-00000A0A l1-00000D0D n1-00000E0E", "p1-00000A0A s1-00000D0D n1-00000E0E", "e1-00000A0A" }) do
			keys[i] = come(24 * i)
			accept({ id = "A:" .. keys[i], author = OFF, n = "Molten Core", s = GE():Event(keys[i]).s, p = p }, "eventlog")
		end
		return keys
	end

	it("numbers over what is kept, by name; no score, no ranking", function()
		three()
		local f = open()
		V():SetMode("players") settle()
		falsy(f.table:IsShown()) truthy(f.players:IsShown()) falsy(f.confirm:IsShown()) falsy(f.field:IsShown())
		local out = {}
		for i, r in ipairs(V().rows) do out[i] = ("%s %d=%d%d%d%d%d"):format(r.name, r.evenings, r.p, r.l, r.s, r.e, r.n) end
		eq(table.concat(out, ", "), "Ann 3=20010, Dan 2=01100, Eve 2=00002")
		contains(said(f.say), "3 players over the last 180 days.") contains(said(f.side.text), "No score and no ranking.")
		eq(f.players.sortId, "name")
	end)

	it("two characters of one player are one row, and an evening counts once", function()
		three()
		for _, char in ipairs({ ANN, DAN }) do
			accept({ id = char, author = char, token = "TOKENOFONEPLAYER", chars = { { guid = ANN, name = "Ann", level = 60 }, { guid = DAN, name = "Dan", level = 60 } } }, "accounts")
		end
		settle()
		local rows = AM().Table()
		eq(#rows, 2)
		for _, r in ipairs(rows) do if r.name ~= "Eve" then eq(r.evenings, 3) eq(r.p, 2) eq(r.e, 1) eq(r.l + r.s, 0) end end
	end)

	it("both are exported like the other officers' tables: names and numbers, never a GUID", function()
		local key = three()[1]
		local f = open(key)
		V():SetMode("players") settle()
		f.export:Click()
		local text = A().ExportBox:GetText()
		contains(text, "name,realm,class,evenings,present,late,stood_in,excused,did_not_come\nAnn,,WARRIOR,3,2,0,0,1,0") lacks(text, "Player-")
		truthy(A().ExportBox:SetFormat("discord")) contains(A().ExportBox:GetText(), "Did not come")
		A().ExportBox:SetFormat("csv") A().ExportBox:Hide()
		V():SetMode("evening") V():Choose(key) settle()
		f.export:Click()
		text = A().ExportBox:GetText()
		contains(text, "name,realm,class,answer,lineup,attendance\nAnn,,WARRIOR,,,present") contains(text, "Eve,,ROGUE,,,did_not_come") lacks(text, "Player-")
		truthy(A().ExportBox:SetFormat("discord")) contains(A().ExportBox:GetText(), "Molten Core, ")
		A().ExportBox:SetFormat("csv")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("FDCP as the source of the raid (EVT-39, §10.1)", function()
	before_boot(setup())
	local night, wrote
	local function install()
		night, wrote = nil, 0
		local calls = { IsReady = function() return true end, GetVersion = function() return "1.0.4" end, GetNight = function() return night end,
			RegisterCallback = function() return true end, UnregisterCallback = function() return true end }
		Mock.addons.FinlandDragonCreditPoints = { loaded = true, version = "1.0.4" }
		FinlandDragonCreditPointsAPI = setmetatable({}, { __index = function(_, k) if k == "API_VERSION" then return 1 end return calls[k] end, __newindex = function() wrote = wrote + 1 end })
		A().Integrations:Refresh()
		truthy(A().Integrations:SetSource("raid", "fdcp"))
	end

	it("its night says who had a place; nothing of FDCP is written, and the page says that its attendance is another one", function()
		install()
		local key = evening()
		night = { date = A().Dates.IsoStamp(GE():Event(key).s):sub(1, 10), raid = { "Ann-TestRealm", "Bob-TestRealm" }, bench = { "Eve-TestRealm" } }
		eq(states(key), "Ann p, Bob l, Dan -, Eve -, Fay -, Gus e, Hal -?", "Accord's own line-up is not the one of this raid")
		raid(ANN)
		AM().Use(key, AM().Read(key).raid)
		contains(states(key), "Ann p, Bob n?, Dan -, Eve -")
		local f = open(key)
		contains(said(f.side.text), "FDCP keeps its own attendance for the credits.")
		f.confirm:Click() settle()
		eq(wrote, 0) notNil(EL():Get(key))
	end)

	it("without a night on this computer nobody is said not to have come", function()
		install()
		local key = evening()
		eq(states(key), "Ann -, Bob -, Dan -, Eve -, Fay -, Gus e, Hal -?")
		raid(ANN)
		local read = AM().Read(key)
		contains(AM().ReadText(read), "FDCP gives no line-up here")
		AM().Use(key, read.raid)
		contains(states(key), "Ann p, Bob -?, Dan -?, Eve -?, Fay -, Gus e, Hal -?") lacks(states(key), " n")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the panel of the guild window", function()
	before_boot(setup{ narrow = true })

	it("has no card beside, only the icons of the answers, and everything else", function()
		local key = evening()
		local f = open(key, 420)
		falsy(f.side:IsShown()) eq(#f.table.columns, 3)
		truthy(f.confirm:IsShown()) truthy(f.read:IsShown()) truthy(f.field:IsShown())
		rowOf("Ann").states[2]:Click() eq(chosen("Ann"), "l")
		local tip = {}
		for i, l in ipairs(V().Tip(rowOf("Ann").data)) do tip[i] = type(l) == "table" and l.text or l end
		contains(table.concat(tip, " | "), "Line-up: Group 1") contains(table.concat(tip, " | "), "Had said: Coming")
		V():SetMode("players") settle() truthy(f.players:IsShown())
		eq(#Mock.errors, 0)
	end)
end)

describe("What I share (§11)", function()
	before_boot(setup())
	it("says how many attendances this officer confirmed, never who", function()
		truthy(EL():Confirm(evening(), { [EVE] = "n" }))
		local row
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "otools" then row = r end end
		contains(table.concat(row.lines, " | "), "Attendances you confirmed: 1") lacks(table.concat(row.lines, " | "), "Eve")
	end)
end)

describe("who is no officer any more", function()
	before_boot(setup())
	it("loses what was not saved and the page at once (OFF-10)", function()
		local key = evening()
		open(key)
		rowOf("Ann").states[5]:Click()
		notNil(AM().drafts[key])
		A().Bus:Emit("OFFICER_PURGED", 0)
		isNil(AM().drafts[key]) isNil(V().model)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The page Warnings, the line of the member card and the column of the Roster (M32.9; SPEC-30 §7.2, §9.1, §9.6; EVT-48 to EVT-51, EVT-54)
---------------------------------------------------------------------------------------------------------------------
local function GW() return AzerothAccord.GuildWarnings end
local function WV() return AzerothAccord.WarningsView end
local TEXT = "Signed up and placed in group 1, did not come."
local function hasWarnings() for _, p in ipairs(Shell():PageList("officers")) do if p.key == "officers:warnings" then return true end end return false end
local function wsize(w) local f = WV().holder f:SetWidth(w) f:SetHeight(560) Mock.RunScript(f, "OnSizeChanged") settle() end
local function wopen(guid, w) truthy(WV():Open(guid)) wsize(w or 1000) return WV().holder end
local function section(guid)
	local s = WV().CardSection(A().MemberCard.EntryFor(guid))
	local out = {}
	for i, l in ipairs(s and s.lines or {}) do out[i] = l.text end
	return s, table.concat(out, " | ")
end
local function click(b) b:Click() Mock.Advance(1) end   -- the second click of a confirm comes after its guard

describe("the warnings with the switch off (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })
	it("no page, no line on the card, no column, no write", function()
		truthy(Shell():OpenView("officers"))
		falsy(hasWarnings()) falsy(GW().CanSee()) eq(WV():Open(), false) isNil(WV().holder)
		isNil(WV().CardSection(A().MemberCard.EntryFor(BOB)))
		falsy(A().RosterModel.ColumnOn(A().RosterModel.COLUMN.warnings))
		eq(puts(function() eq(select(2, GW():Give(BOB, "n", TEXT)), "off") end), 0)
	end)
end)

describe("who sees the warnings (EVT-03, §8)", function()
	describe("a raid leader of a chosen rank", function()
		before_boot(setup{ rank = 2 })
		it("sees the number like everybody and no page, no button, no register", function()
			accept({ id = "events", author = OFF, ranks = { { i = 2, n = "Raid lead" } } }, "guildcfg")
			truthy(GE().CanOfficial()) falsy(GW().CanSee()) falsy(hasWarnings()) eq(WV():Open(EVE), false)
			accept({ id = "K:" .. OFF .. ":5", author = OFF, c = EVE, time = GetServerTime() - HOUR })
			local s, text = section(EVE)
			eq(s.count, 1) contains(text, "Warnings: 1") lacks(text, "Give a warning")
			eq(select(2, GW():Give(EVE, "n", TEXT)), "authority") eq(#GW():List(), 0)
		end)
	end)

	describe("a member", function()
		before_boot(setup{ rank = 3 })
		it("finds no page, and a warning that somebody sends is refused on every channel", function()
			falsy(hasWarnings()) falsy(GW().CanSee())
			local rec = { id = "W:" .. OFF .. ":5", author = OFF, rev = 1, time = GetServerTime(), c = EVE, k = "n", n = TEXT, d = GetServerTime() }
			for _, dist in ipairs({ "GUILD", "WHISPER", "OFFICER" }) do falsy(S():Accept("eventlog", rec, { sender = "Officer", dist = dist }), dist) end
			eq(S():Count("eventlog"), 0)
		end)
	end)
end)

describe("the page Warnings (EVT-48 to EVT-51)", function()
	before_boot(setup())

	it("is under Officers, Members, after Attendance, with the icon warning", function()
		truthy(Shell():OpenView("officers")) truthy(hasWarnings())
		local list = Shell().CATEGORIES and Shell().CATEGORIES.officers
		local pages = {}
		for _, c in ipairs(list or {}) do if c.id == "members" then pages = c.pages end end
		local at = {}
		for i, p in ipairs(pages) do at[p] = i end
		truthy(at["officers:warnings"] and at["officers:attendance"] and at["officers:warnings"] == at["officers:attendance"] + 1, "after Attendance")
		eq(Shell().PAGE_ICONS["officers:warnings"], "warning")
	end)

	it("EVT-48: the form shows the player's warnings first, and gives one only with the second click", function()
		local old = GW():Give(BOB, "l", "Came late without a word.")
		local f = wopen(BOB)
		eq(WV().mode, "give") truthy(f.pick:IsShown()) falsy(f.table:IsShown())
		contains(said(f.has), "Their number now: 1. In the register: 1.") contains(said(f.has), "Late without a word")
		falsy(f.send:IsEnabled(), "nothing chosen yet")
		f.kinds:Select("n") settle()
		f.text:SetText(TEXT) settle()
		truthy(f.send:IsEnabled())
		eq(puts(function() click(f.send) end), 0, "the first click writes nothing")
		eq(f.send:GetLabel(), "Confirm") contains(said(f.say), "Press Confirm to give the warning.")
		eq(puts(function() click(f.send) settle() end), 2, "the second: the warning and its mark")
		eq(WV().mode, "list") eq(GW().Count(BOB), 2) contains(said(f.say), "Warning given.")
		eq(WV().row.text, TEXT) eq(WV().row.kind, "n")
		-- a change after the first click asks again
		WV():Give(EVE) settle()
		f.kinds:Select("o") settle() f.text:SetText("Rude in the raid chat.") settle()
		click(f.send) f.text:SetText("Rude in the raid chat, twice.") settle()
		eq(puts(function() click(f.send) end), 0, "the text changed: the click arms it again")
		eq(old.c, BOB)
	end)

	it("what is wrong is said in words beside the form, and Cancel leaves without writing", function()
		local f = wopen(BOB)
		f.kinds:Select("b") settle() f.text:SetText("|cffff0000red") settle()
		click(f.send) click(f.send) settle()
		contains(said(f.say), "Write what happened: up to 200 letters, no codes.") eq(WV().mode, "give")
		eq(puts(function() click(f.cancel) settle() end), 0) eq(WV().mode, "list")
		eq(WV().ErrorText("nonsense"), "Not saved (nonsense).")
	end)

	it("the register: filters with their counts, a row opens what happened, EVT-49 takes it back with why and a second click", function()
		local a1 = GW():Give(BOB, "n", TEXT)
		GW():Give(EVE, "b", "Rude in the raid chat.")
		local f = wopen()
		eq(#WV().rows, 2, "both count")
		WV():Select(a1.id) settle()
		truthy(f.detail:IsShown()) contains(said(f.dText), TEXT) contains(said(f.dBy), "Given by " .. (A().ScheduleView.Who(ME)))
		click(f.takeBack) click(f.takeBack) settle()
		contains(said(f.say), "Write why: up to 100 letters.") eq(GW().Count(BOB), 1)
		f.why:SetText("A mistake: he had told us.") settle()
		eq(puts(function() click(f.takeBack) end), 0, "the first click") eq(f.takeBack:GetLabel(), "Confirm")
		click(f.takeBack) settle()
		eq(GW().Count(BOB), 0, "at once") contains(said(f.say), "Taken back. It no longer counts.")
		truthy(WV().row.back) falsy(f.takeBack:IsShown()) contains(said(f.dBack), "Taken back by " .. (A().ScheduleView.Who(ME))) contains(said(f.dBack), "A mistake: he had told us.")
		WV():SetFilter("counting") settle() eq(#WV().rows, 1)
		WV():SetFilter("back") settle() eq(#WV().rows, 1) eq(WV().rows[1].id, a1.id)
		WV():SetFilter("all") settle() eq(#WV().rows, 2)
		O():OnSearch("rude") settle() eq(#WV().rows, 1) O():OnSearch("")
		local tip = {}
		for i, l in ipairs(WV().Tip(WV().rows[1])) do tip[i] = type(l) == "table" and l.text or l end
		truthy(#tip >= 3)
	end)

	it("EVT-51: the foot says that the number and the register do not agree, and Put it right repairs it", function()
		local put = S().Put
		S().Put = function(self, set, id, body) if set == "events" then return nil, "size" end return put(self, set, id, body) end
		local rec, why = GW():Give(BOB, "n", TEXT)
		S().Put = put
		eq(why, "mark")
		Mock.Advance(GW().GRACE + 1, 5)
		local f = wopen()
		truthy(f.repair:IsShown()) contains(said(f.say), "The number and the register do not agree: 1")
		WV():Select(rec.id) settle() contains(said(f.dBack), "Not counted: its mark is missing.")
		eq(puts(function() f.repair:Click() settle() end), 1)
		eq(GW().Count(BOB), 1) falsy(f.repair:IsShown()) contains(said(f.say), "Put right: 1.")
	end)

	it("the card beside says what every member sees and what the warned player reads; never the officer or why", function()
		local rec = GW():Give(BOB, "n", TEXT)
		local f = wopen()
		WV():Select(rec.id) settle()
		local c = f.side
		truthy(c:IsShown())
		eq(said(c.head1), "What every member sees") eq(said(c.count), "Warnings: 1") contains(said(c.text1), "No reason, no event, no officer.")
		eq(said(c.head2), "What Bob also sees") contains(said(c.body), TEXT) contains(said(c.text2), "without the officer's name")
		for _, fs in ipairs({ c.what, c.body, c.text2 }) do lacks(said(fs), "Officer") end
		GW():TakeBack(rec.id, "A mistake.") settle()
		contains(said(c.text2), "Told that it was taken back, without why.") lacks(said(c.text2), "A mistake.")
		wsize(500)
		falsy(f.side:IsShown(), "a narrow page has no card beside") eq(#Mock.errors, 0)
	end)

	it("EVT-50: the line of the member card for everybody, the button for officers, and the Roster column the player switches on", function()
		GW():Give(BOB, "n", TEXT)
		local s, text = section(BOB)
		eq(s.id, "warnings") eq(s.count, 1) contains(text, "Warnings: 1") contains(text, "Give a warning") lacks(text, TEXT)
		local _, mine = section(ME)
		contains(mine, "Warnings: 0")
		local M = A().RosterModel
		local col = M.COLUMN.warnings
		truthy(M.ColumnOn(col))
		local default = false
		for _, id in ipairs(M.DEFAULT_COLUMNS) do if id == "warnings" then default = true end end
		falsy(default, "the player switches it on")
		eq((M.Cell("warnings", A().Roster:ByGUID(BOB))), "1") eq((M.Cell("warnings", A().Roster:ByGUID(EVE))), "")
		for _, l in ipairs(s.lines) do if l.onClick then l.onClick() end end
		settle()
		eq(WV().mode, "give") eq(WV().draft.char, BOB)
	end)

	it("EVT-54: the own card lists the own warnings as they came, without the officer's name; the notice opens it", function()
		local W = GW()
		W.File({ t = "WARN", k = "w", r = "1234abcd", c = ME, w = "l", n = "Came an hour late.", d = GetServerTime() - DAY, h = "Molten Core", s = A().Calendar.RealmNow() - DAY })
		local _, text = section(ME)
		contains(text, "Late without a word") contains(text, "Molten Core") contains(text, "Came an hour late.") contains(text, "Counts until")
		lacks(text, "Officer")
		truthy(A().Notify:Find("events", "warned:1234abcd"))
		W.File({ t = "WARN", k = "w", r = "1234abcd", c = ME, w = "l", n = "Came an hour late.", d = GetServerTime() - DAY, h = "Molten Core", s = A().Calendar.RealmNow() - DAY, b = true })
		_, text = section(ME)
		contains(text, "Taken back")
		W.File({ t = "WARN", k = "w", r = "1234abcd", c = ME, w = "l", n = "Came an hour late.", d = GetServerTime() - DAY })
		_, text = section(ME)
		contains(text, "Taken back", "a taken back one never counts again")
	end)

	it("What I share: how many warnings this officer gave, and the marks, never who or why", function()
		GW():Give(EVE, "n", TEXT)
		local all = {}
		for _, r in ipairs(A().ShareModel.Describe()) do for _, l in ipairs(r.lines) do all[#all + 1] = l end end
		all = table.concat(all, " | ")
		contains(all, "Warnings you gave or took back: 1") contains(all, "mark of a warning you gave") lacks(all, EVE) lacks(all, TEXT)
	end)
end)

describe("the warnings in a narrow page", function()
	before_boot(setup{ narrow = true })
	it("has the register without the card beside, and the form", function()
		GW():Give(BOB, "n", TEXT)
		local f = wopen(nil, 500)
		falsy(f.side:IsShown()) eq(#WV().rows, 1)
		WV():Give(BOB) settle() truthy(f.text:IsShown())
		eq(#Mock.errors, 0)
	end)
end)

describe("an officer who is no officer any more", function()
	before_boot(setup())
	it("loses the form and the page at once (OFF-10)", function()
		wopen(BOB)
		notNil(WV().draft)
		A().Bus:Emit("OFFICER_PURGED", 0)
		isNil(WV().draft) eq(WV().mode, "list")
	end)
end)
