-- The line-up of a guild event (M32.6; SPEC-30 §4.3, §5, §9.3, §10.1; EVT-30, EVT-32 to EVT-39): the groups, the reserve and who is not taken; one save is one
-- record; what is not saved stays after a /reload; two writers; Fill by role; roles that are short and the MS2; who has not answered and who is away; a member
-- added by hand; who took the answer back; members only read; FDCP as the source; click, menu, drag and keyboard; the narrow panel; nothing with the switch
-- off. The rules of the places are the data module's: test_events_places.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function C() return AzerothAccord.ScheduleCard end
local function P() return AzerothAccord.ScheduleLineup end
local function LM() return AzerothAccord.ScheduleLineupModel end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ANN, DAN, FAY, GUS, HAL, IVY = "Player-1-00000A0A", "Player-1-00000D0D", "Player-1-00000F0F", "Player-1-00000606", "Player-1-00000707", "Player-1-00000808"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me", [ANN] = "Ann", [DAN] = "Dan", [FAY] = "Fay", [GUS] = "Gus", [HAL] = "Hal", [IVY] = "Ivy" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		if opts.narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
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

local function evening(days) return (math.floor(A().Calendar.RealmNow() / DAY) + days) * DAY + 20 * HOUR + 1800 end
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
local function come(kind, creator, days, more)
	count = count + 1
	local key = ("%s%d:%s:%d"):format(kind, math.floor(evening(days) / DAY), creator, count)
	local rec = with({ id = "E:" .. key, author = creator, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(days) }, more)
	if creator == ME then rec.id, rec.author = nil, nil truthy(S():Put(SET, "E:" .. key, rec)) else accept(rec) end
	return key
end
local function sign(char, key, ago, more)
	return accept(with({ id = "S:" .. char .. ":" .. key, author = char, a = "c", s = 1, r = "r", p = GetServerTime() - ago, t = GE():Event(key).s,
		time = GetServerTime() - math.min(ago, 5) }, more))
end
local function change(char, key, more)   -- a later answer of the same player
	local old, copy = S():Get(SET, "S:" .. char .. ":" .. key), {}
	for k, v in pairs(old) do copy[k] = v end
	return accept(with(with(copy, { rev = old.rev + 1, time = GetServerTime() + 1 }), more))
end
-- A line-up that the other officer saved.
local function theirs(key, places)
	local old = S():Get(SET, "L:" .. key)
	return accept({ id = "L:" .. key, author = OFF, p = places, rev = old and old.rev + 1 or 1, time = GetServerTime() + (old and 5 or 0), of = key:sub(1, 1) == "m" and true or nil })
end
local function absent(guid)   -- declared by an officer, from today for five days
	local t = GetServerTime()
	truthy(S():Accept("absence", { id = guid .. ":off", author = OFF, rev = 1, time = t, char = guid, from = A().Timeline.DayOf(t), ["until"] = A().Timeline.DayOf(t + 5 * DAY) },
		{ sender = "Officer", dist = "OFFICER" }))
end

local function size(w, h) local f = V().frame T.resize(f, w, h or 600) Mock.RunScript(f, "OnSizeChanged") end
local function settle() Mock.Advance(2) end
local function open(key, w)
	truthy(V():Open(key))
	size(w or 1100)
	settle()
	truthy(P():Open(key))
	settle()
	return P().frame
end
local function said(fs) return fs:GetText() or "" end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function lacks(whole, part) falsy((whole or ""):find(part, 1, true), tostring(whole)) end
local function model() return LM().Model(P().key) end
local function names(list) local out = {} for i, p in ipairs(list) do out[i] = p.name end return table.concat(out, " ") end
local function group(g) return names(model().groups[g]) end
local function cells(c) local out = {} for _, b in ipairs(c.cells) do if b:IsShown() then out[#out + 1] = b end end return out end
local function cellOf(name, c)
	for _, b in ipairs(cells(c or P().frame.groups)) do if b.person and b.person.name == name then return b end end
	return nil
end
local function free(g)
	for _, b in ipairs(cells(P().frame.groups)) do if b.group == g and not b.person then return b end end
	return nil
end
local function words(c)
	local out = {}
	for _, h in ipairs(c.heads) do if h:IsShown() then out[#out + 1] = said(h.text) end end
	for _, n in ipairs(c.notes) do if n:IsShown() then out[#out + 1] = said(n) end end
	return table.concat(out, " | ")
end
local function command(text) local f = P().frame.field f.edit:SetFocus() Mock.TypeInto(f.edit, text) end
local function enter() Mock.RunScript(P().frame.field.edit, "OnEnterPressed") end
local function puts(fn)   -- how many records the addon writes while `fn` runs
	local put, n = S().Put, 0
	S().Put = function(...) n = n + 1 return put(...) end
	fn()
	S().Put = put
	return n
end
-- An official raid of 10: 2 tanks, 2 healers, 3 melee, 3 ranged; four players come, Fay does not know.
local function raid(more)
	local key = come("o", OFF, 2, with({ m = 10, r = { t = 2, h = 2, m = 3, r = 3 } }, more))
	sign(ANN, key, 500, { r = "t", s = 3 })
	sign(DAN, key, 400, { r = "h", s = 1 })
	sign(EVE, key, 300, { r = "m", s = 2 })
	sign(BOB, key, 200, { r = "r", s = 3 })
	sign(FAY, key, 100, { r = "r", s = 2, a = "t", p = "nil" })
	return key
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no page, no draft, no write", function()
		local key = "o20600:" .. OFF .. ":1"
		eq(P():Open(key), false) isNil(P().frame) isNil(P().key)
		isNil(LM().Model(key)) isNil((LM().Move(key, BOB, 1))) isNil((LM().Fill(key)))
		eq(LM().Save(key).why, "authority")
		isNil(A().GuildKey:Data().lineups)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page of who makes the line-up (EVT-33)", function()
	before_boot(setup())

	it("opens from the card, shows who is not placed in the order of the sign-ups, and only as many groups as the event needs", function()
		local key = raid()
		truthy(V():Open(key)) size(1100) settle()
		local button = C().frame.lineup
		truthy(button:IsShown()) eq(button:GetLabel(), "Line-up")
		button:Click() settle()
		local f = P().frame
		truthy(f:IsShown()) falsy(C().frame:IsShown())
		eq(names(model().free), "Ann Dan Eve Bob Fay")
		eq(model().shown, 2, "ten places are two groups")
		contains(words(f.free), "Not placed (5)") contains(words(f.groups), "Group 2") lacks(words(f.groups), "Group 3") contains(words(f.groups), "Reserve (0)")
		lacks(words(f.groups), "Not taken")
		f.back:Click()
		isNil(P().key) truthy(C().frame:IsShown()) falsy(f:IsShown())
	end)

	it("eight groups without a limit; not taken only for a member run", function()
		local key = come("m", ME, 2, { m = "nil" })
		open(key)
		eq(model().shown, 8) contains(words(P().frame.groups), "Group 8") contains(words(P().frame.groups), "Not taken (0)")
		truthy(LM().Move(key, EVE, 9)) eq(group(9), "Eve")
		local o = come("o", OFF, 2, { m = 40 })
		open(o)
		eq(model().shown, 8)
		eq(select(2, LM().Move(o, EVE, 9)), "lineup") eq(select(2, LM().Move(o, EVE, 10)), "lineup")
	end)

	it("a place has a character and a role: the role of the sign-up, and another one of the class when it is chosen", function()
		local key = raid()
		open(key)
		truthy(LM().Move(key, ANN, 1))
		eq(model().groups[1][1].role, "t")
		truthy(LM().SetRole(key, ANN, "m"))
		eq(model().groups[1][1].role, "m") eq(model().roles[1].n, 0) eq(model().roles[3].n, 1)
		eq(table.concat(LM().RolesOf("WARRIOR", "t")), "tm") eq(table.concat(LM().RolesOf("ROGUE", "m")), "m")
	end)

	it("a full group takes nobody else, and says so; on somebody they change places", function()
		local key = come("o", OFF, 2)
		open(key)
		for _, c in ipairs({ ANN, DAN, EVE, BOB, FAY }) do truthy(LM().Move(key, c, 1)) end
		eq(select(2, LM().Move(key, GUS, 1)), "seats")
		falsy(P():Place(GUS, 1)) contains(said(P().frame.say), "This group is full.")
		truthy(LM().Move(key, GUS, 2))
		truthy(LM().Move(key, GUS, 1, DAN))
		eq(group(1), "Ann Gus Eve Bob Fay") eq(group(2), "Dan")
		truthy(LM().Move(key, ANN, 1, FAY)) eq(group(1), "Fay Gus Eve Bob Ann")
		-- somebody without a place takes the seat of who is there when there is no free one
		truthy(LM().Move(key, HAL, 1, EVE)) eq(group(1), "Fay Gus Hal Bob Ann")
	end)

	it("the reserve keeps the order of the organiser: on somebody means before them", function()
		local key = raid()
		open(key)
		for _, c in ipairs({ ANN, DAN, EVE }) do truthy(LM().Move(key, c, 0)) end
		truthy(LM().Move(key, EVE, 0, ANN))
		eq(group(0), "Eve Ann Dan")
		truthy(LM().Save(key).rec)
		local st = GE():Standing(key)
		eq(st.reserve[1].char, EVE) eq(st.reserve[2].char, ANN) eq(st.reserve[3].char, DAN) eq(st.reserve[4].char, BOB)
	end)

	it("one character for each player: another one of theirs is refused with the name", function()
		local key = raid()
		local t = GetServerTime()
		for _, one in ipairs({ { EVE, "Eve" }, { GUS, "Gus" } }) do
			truthy(S():Accept("accounts", { id = one[1], author = one[1], rev = 1, time = t, token = "TOKEN", main = EVE, chars = {
				{ guid = EVE, name = "Eve", classID = 4, level = 60 }, { guid = GUS, name = "Gus", classID = 1, level = 60 } } }, { sender = one[2], dist = "GUILD" }))
		end
		truthy(S():SameAccount(EVE, GUS))
		open(key)
		truthy(LM().Move(key, EVE, 1))
		local ok, why, who = LM().Move(key, GUS, 2)
		isNil(ok) eq(why, "other") eq(who, EVE)
		falsy(P():Place(GUS, 2)) contains(said(P().frame.say), "This player is already in the line-up with Eve.")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("one save is one record; the draft stays on this computer (EVT-34)", function()
	before_boot(setup())

	it("moving, filling, choosing and looking write nothing; Save writes one record, however many moved", function()
		local key = raid()
		eq(puts(function()
			open(key)
			P():Do("fill")
			P():Place(ANN, 2) P():Place(BOB, 0) P():Role(ANN, "m")
			P():Do("undo")
			V():Changed() settle()
		end), 0)
		eq(model().unsaved, 4) contains(said(P().frame.say), "4 changes not saved")
		isNil(GE():Lineup(key))
		eq(puts(function() P().frame.save:Click() end), 1)
		eq(GE():Lineup(key).p, "1h1-00000D0D 1m1-00000E0E 2t1-00000A0A 0r1-00000B0B")
		contains(said(P().frame.say), "Line-up saved.") eq(model().unsaved, 0) isNil(LM().Draft(key))
		falsy(P().frame.save:IsEnabled()) falsy(P().frame.undo:IsEnabled())
		eq(puts(function() eq(LM().Save(key).why, "same") P():Do("save") end), 0)
		-- the places of everybody follow the saved line-up (EVT-30)
		local st = GE():Standing(key)
		truthy(st.line) eq(st.rows[ANN].group, 2) eq(st.rows[BOB].wait, 1)
	end)

	it("the count of what is not saved is the players that moved; back where they were there is no draft", function()
		local key = raid()
		theirs(key, "1t1-00000A0A 1h1-00000D0D")
		open(key)
		eq(model().unsaved, 0)
		LM().Move(key, ANN, 2) eq(model().unsaved, 1)
		LM().Move(key, EVE, 1) eq(model().unsaved, 2)
		LM().Move(key, EVE, nil) LM().Move(key, ANN, 1)
		eq(LM().Unsaved(key), 1, "only the order inside the group")
		LM().Move(key, ANN, 1, DAN)
		eq(LM().Unsaved(key), 0) isNil(LM().Draft(key))
	end)

	it("Undo takes back every step; a saved empty line-up gives the places back to the order of the sign-ups", function()
		local key = raid()
		theirs(key, "1t1-00000A0A")
		open(key)
		eq(#GE():Standing(key).places, 1)
		LM().Move(key, DAN, 1)
		P():Do("clear") eq(group(1), "") contains(said(P().frame.say), "go back to the order of the sign-ups")
		P():Do("undo") eq(group(1), "Ann Dan")
		P():Do("restore") eq(group(1), "Ann") isNil(LM().Draft(key))
		P():Do("undo") eq(group(1), "Ann Dan")
		P():Do("clear")
		truthy(P():Do("save"))
		eq(GE():Lineup(key).p, "")
		local st = GE():Standing(key)
		isNil(st.line) eq(#st.places, 4) eq(st.places[1].char, ANN)
	end)

	it("a second save of the organiser is another version of the same record", function()
		local key = raid()
		open(key)
		LM().Move(key, ANN, 1) truthy(LM().Save(key).rec)
		Mock.Advance(5)
		LM().Move(key, DAN, 1) truthy(LM().Save(key).rec)
		eq(GE():Lineup(key).p, "1t1-00000A0A 1h1-00000D0D")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("after a /reload (EVT-34)", function()
	before_boot(setup())

	it("what was not saved is still here with its mark, and was not sent", function()
		local key = raid()
		open(key)
		LM().Move(key, ANN, 1) LM().Move(key, FAY, 0)
		Mock.Advance(30)
		Mock.Reload()
		Mock.Advance(30)
		isNil(GE():Lineup(key))
		truthy(V():Open(key)) size(1100) settle()
		contains(said(C().frame.done), "Line-up: 2 changes not saved")
		C().frame.lineup:Click() settle()
		eq(group(1), "Ann") eq(group(0), "Fay") eq(model().unsaved, 2)
		contains(said(P().frame.say), "2 changes not saved")
		falsy(P().frame.undo:IsEnabled(), "the steps are of one session") truthy(P().frame.restore:IsEnabled())
		truthy(P():Do("save")) eq(GE():Lineup(key).p, "1t1-00000A0A 0r1-00000F0F")
	end)

	it("a draft goes with its event, and one that cannot be read is none", function()
		local key, other = raid(), raid()
		LM().Move(key, ANN, 1)
		local all = A().GuildKey:Data().lineups
		all["o10000:" .. OFF .. ":9"] = { p = "1t1-00000A0A", seen = "none" }
		LM().Move(other, ANN, 1)
		isNil(all["o10000:" .. OFF .. ":9"]) truthy(all[key]) truthy(all[other])
		all[key] = { p = "rubbish" }
		isNil(LM().Draft(key)) eq(names(LM().Model(key).groups[1]), "")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("two people make the line-up at the same time (SPEC-30 §6.6)", function()
	before_boot(setup())

	it("a newer one that came meanwhile is said before the save and at it; nothing of mine is lost, and the second save is the answer", function()
		local key = raid()
		theirs(key, "1t1-00000A0A")
		open(key)
		LM().Move(key, DAN, 1)
		Mock.Advance(10)
		theirs(key, "1m1-00000E0E")
		V():Changed() settle()
		truthy(model().newer) contains(said(P().frame.say), "Somebody saved another line-up while you wrote.")
		eq(group(1), "Ann Dan", "mine is as it was")
		eq(puts(function() P().frame.save:Click() end), 0) eq(GE():Lineup(key).p, "1m1-00000E0E")
		eq(group(1), "Ann Dan") contains(said(P().frame.say), "Somebody saved another line-up while you wrote.")
		truthy(P():Do("save"))
		eq(GE():Lineup(key).p, "1t1-00000A0A 1h1-00000D0D")
	end)

	it("the other one can be taken, and mine comes back with Undo", function()
		local key = raid()
		open(key)
		LM().Move(key, DAN, 1)
		theirs(key, "1m1-00000E0E")
		P():Do("restore")
		eq(group(1), "Eve") falsy(model().newer) eq(model().unsaved, 0)
		P():Do("undo")
		eq(group(1), "Dan") falsy(model().newer, "it was seen")
		truthy(P():Do("save")) eq(GE():Lineup(key).p, "1h1-00000D0D")
	end)

	it("without a draft the newer line-up shows by itself", function()
		local key = raid()
		open(key)
		theirs(key, "2m1-00000E0E")
		V():Changed() settle()
		truthy(cellOf("Eve")) eq(cellOf("Eve").group, 2)
		contains(said(P().frame.say), "Saved by Officer")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Fill by role (EVT-35)", function()
	before_boot(setup())

	it("places who said that they come, by role; nobody who is placed is moved; the reserve and the tentative are left", function()
		local key = raid()
		sign(IVY, key, 50, { r = "h", s = 3, a = "r" })
		open(key)
		LM().Move(key, EVE, 2)
		P().frame.fill:Click()
		eq(group(2), "Eve") eq(group(1), "Ann Dan Bob")
		contains(said(P().frame.say), "Placed: 3, on the reserve: 0. Left for you: 2.")
		eq(names(model().free), "Ivy Fay")
		P():Do("fill")
		contains(said(P().frame.say), "Nobody is left to fill in.")
	end)

	it("who is too many for the role goes on the reserve, and the first who signed up has the place", function()
		local key = come("o", OFF, 2, { m = 4, r = { t = 1, h = 1, m = 1, r = 1 } })
		sign(GUS, key, 900, { r = "t", s = 3 }) sign(ANN, key, 100, { r = "t", s = 3 })
		open(key)
		P():Do("fill")
		eq(group(1), "Gus", "not the first by name") eq(group(0), "Ann")
	end)

	it("spreads the tanks and the healers over the groups", function()
		local key = come("o", OFF, 2, { m = 10, r = { t = 2, h = 2, m = 3, r = 3 } })
		sign(ANN, key, 900, { r = "t", s = 3 }) sign(GUS, key, 800, { r = "t", s = 3 }) sign(DAN, key, 700, { r = "h" }) sign(HAL, key, 600, { r = "h" })
		sign(EVE, key, 500, { r = "m" }) sign(BOB, key, 400) sign(FAY, key, 300)
		open(key)
		P():Do("fill")
		eq(group(1), "Ann Dan Eve Bob Fay") eq(group(2), "Gus Hal")
	end)

	it("without places for the roles it fills the event in the order tank, healer, melee, ranged", function()
		local key = come("m", ME, 2, { m = 2 })
		sign(BOB, key, 900) sign(ANN, key, 100, { r = "t", s = 3 }) sign(DAN, key, 50, { r = "h" })
		open(key)
		P():Do("fill")
		eq(group(1), "Ann Dan") eq(group(0), "Bob")
	end)

	it("who came after the closing, or is under the level, is not placed alone; the organiser may", function()
		local key = come("o", OFF, 2, { m = 10, v = 50, st = "c", z = GetServerTime() - 200 })
		sign(ANN, key, 900, { r = "t", s = 3 }) sign(DAN, key, 100, { r = "h" }) sign(BOB, key, 900)
		open(key)
		P():Do("fill")
		eq(group(1), "Ann") eq(names(model().free), "Dan Bob")
		eq(model().free[2].icon, "warning")
		truthy(LM().Move(key, BOB, 1)) truthy(LM().Move(key, DAN, 1)) eq(group(1), "Ann Bob Dan")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("roles that are short, the MS2, no answer and absences (EVT-36, EVT-37)", function()
	before_boot(setup())

	local function season()
		local t = GetServerTime()
		truthy(A().Season:Open("First"))
		local n = A().Season:Current().n
		local function declare(guid, class, ms1, r1, ms2, r2)
			truthy(S():Accept("season", { id = ("E:%d:%s"):format(n, guid), author = guid, rev = 1, time = t, kind = "entry", n = n, class = class, first = t,
				ms1 = { spec = ms1, role = r1 }, ms2 = ms2 and { spec = ms2, role = r2 } or nil }, { sender = NAME[guid], dist = "GUILD" }))
		end
		declare(ANN, "WARRIOR", "PROTECTION", "tank") declare(GUS, "WARRIOR", "FURY", "melee", "PROTECTION", "tank")
		declare(IVY, "DRUID", "RESTORATION", "healer") declare(HAL, "PALADIN", "HOLY", "healer")
	end

	it("each role against the event's number; who could fill a short one with MS2", function()
		season()
		local key = raid()
		sign(GUS, key, 50, { r = "m", s = 2 })
		open(key)
		eq(model().roles[1].max, 2) truthy(model().roles[1].short)
		LM().Move(key, ANN, 1) LM().Move(key, GUS, 1)
		local m = model()
		eq(m.roles[1].n, 1) eq(m.offers[1].letter, "t") eq(names(m.offers[1].people), "Gus")
		V():Draw()
		contains(words(P().frame.roles), "Can also be tank") contains(words(P().frame.roles), "Their MS2 of this season.")
		truthy(cellOf("Gus", P().frame.roles))
		LM().SetRole(key, GUS, "t")
		falsy(model().roles[1].short) eq(#model().offers, 0)
	end)

	it("officers see who of the season has not answered, and who is away that day; a click and a group place them by hand with MS1", function()
		season()
		local key = raid()
		absent(HAL)
		open(key)
		eq(names(model().silent), "Gus Ivy") eq(names(model().away), "Hal")
		contains(words(P().frame.free), "No answer (2)") contains(words(P().frame.free), "Away that day (1)")
		cellOf("Ivy", P().frame.free):Click()
		free(1):Click()
		eq(group(1), "Ivy") eq(model().groups[1][1].role, "h") truthy(model().groups[1][1].hand)
		eq(names(model().silent), "Gus")
	end)

	it("nobody was expected at a member's run", function()
		season()
		local key = come("m", ME, 2)
		open(key)
		eq(#model().silent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("somebody added by hand, and who took the answer back (EVT-32, EVT-38)", function()
	before_boot(setup())

	it("any member of the guild can be added, with the mark in the record, on the page and on the card", function()
		local key = raid()
		open(key)
		truthy(P():Place(HAL, 2))
		truthy(P():Do("save"))
		contains(GE():Lineup(key).p, "2h+1-00000707")
		truthy(cellOf("Hal").sign:IsShown())
		truthy(GE():Standing(key).rows[HAL].hand)
		eq(select(2, LM().Move(key, "Player-1-0DEAD000", 1)), "gone")
	end)

	it("who says afterwards that they do not come stays, marked, until the organiser moves them", function()
		local key = raid()
		theirs(key, "1t1-00000A0A 1h1-00000D0D")
		change(DAN, key, { a = "w", p = "nil" })
		open(key)
		local p = model().groups[1][2]
		eq(p.name, "Dan") truthy(p.left) eq(p.icon, "warning")
		local tip = {}
		for i, l in ipairs(p.tip) do tip[i] = type(l) == "table" and l.text or l end
		contains(table.concat(tip, " | "), "No longer signed up")
		eq(names(model().free), "Eve Bob Fay", "and is not offered again")
		P():Do("fill") eq(model().groups[1][2].name, "Dan")
		truthy(LM().Move(key, DAN, nil)) lacks(group(1), "Dan")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a member (SPEC-30 §8)", function()
	before_boot(setup{ rank = 3 })

	it("sees no button before a line-up is saved, and reads the groups after; nothing can be changed", function()
		local key = raid()
		truthy(V():Open(key)) size(1100) settle()
		falsy(C().frame.lineup:IsShown()) falsy(P():Open(key))
		theirs(key, "1t1-00000A0A 2h1-00000D0D 0r1-00000B0B")
		V():Changed() settle()
		truthy(C().frame.lineup:IsShown())
		C().frame.lineup:Click() settle()
		local f = P().frame
		eq(model().access, "read") falsy(model().edit) eq(group(1), "Ann") eq(group(2), "Dan") eq(group(0), "Bob")
		for _, b in ipairs({ f.free, f.roles, f.field, f.fill, f.undo, f.save, f.clear, f.restore }) do falsy(b:IsShown()) end
		contains(said(f.say), "Saved by Officer")
		eq(puts(function()
			for _, fn in ipairs({ function() return LM().Move(key, ANN, 2) end, function() return LM().SetRole(key, ANN, "m") end, function() return LM().Clear(key) end,
				function() return LM().Restore(key) end, function() return LM().Fill(key) end }) do
				local ok, why = fn()
				isNil(ok) eq(why, "authority")
			end
			eq(LM().Save(key).why, "authority") falsy(P():Menu(cellOf("Ann"), cellOf("Ann").person))
			P():DragStart(cellOf("Ann").person) isNil(P().dragged)
		end), 0)
		isNil(A().GuildKey:Data().lineups)
		eq(select(2, GE():SaveLineup(key, "")), "authority", "the data module refuses too")
	end)

	it("the organiser of a run makes its line-up, and a run may say who is not taken", function()
		local key = come("m", ME, 2, { m = 5 })
		sign(ANN, key, 90, { r = "t", s = 3 }) sign(EVE, key, 50, { r = "m" })
		open(key)
		eq(model().access, "edit") LM().Move(key, ANN, 1) LM().Move(key, EVE, 9)
		truthy(P():Do("save")) eq(GE():Lineup(key).p, "1t1-00000A0A 9m1-00000E0E") isNil(GE():Lineup(key).of)
		eq(GE():Standing(key).rows[EVE].why, "nottaken")
	end)

	it("somebody else's run is not theirs; an event that is over is only read, a cancelled one has no line-up", function()
		falsy(P():Open(come("m", EVE, 2)))
		local past = come("o", OFF, -1, { time = GetServerTime() - 3 * DAY })
		theirs(past, "1t1-00000A0A")
		open(past) eq(model().access, "read")
		local gone = come("o", OFF, 2, { st = "x" })
		theirs(gone, "1t1-00000A0A")
		falsy(P():Open(gone))
	end)
end)

describe("a chosen rank (SPEC-30 §8)", function()
	before_boot(setup{ rank = 2 })

	it("makes the line-up of an official event and does not see the officers' lists", function()
		truthy(S():Accept("guildcfg", { id = "events", author = OFF, rev = 1, time = GetServerTime(), ranks = { { i = 2, n = "Raid lead" } } }, { sender = "Officer", dist = "GUILD" }))
		local key = raid()
		open(key)
		eq(model().access, "edit") eq(#model().silent, 0) eq(#model().away, 0)
		LM().Move(key, ANN, 1) truthy(P():Do("save"))
	end)
end)

describe("an officer on a member's run (SPEC-30 §8)", function()
	before_boot(setup{ rank = 1 })

	it("may correct it, and the record says that an officer did", function()
		local key = come("m", EVE, 2)
		open(key)
		LM().Move(key, ANN, 1)
		truthy(P():Do("save")) eq(GE():Lineup(key).of, true)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("FDCP as the source of the raid (EVT-39, §10.1)", function()
	before_boot(setup())
	local night, wrote

	local function install()   -- FDCP's public table, which only answers
		night, wrote = nil, 0
		local calls = { IsReady = function() return true end, GetVersion = function() return "1.0.4" end, GetNight = function() return night end,
			RegisterCallback = function() return true end, UnregisterCallback = function() return true end }
		Mock.addons.FinlandDragonCreditPoints = { loaded = true, version = "1.0.4" }
		FinlandDragonCreditPointsAPI = setmetatable({}, { __index = function(_, k) if k == "API_VERSION" then return 1 end return calls[k] end, __newindex = function() wrote = wrote + 1 end })
		A().Integrations:Refresh()
		eq(A().Integrations:State("fdcp").level, 1)
	end

	it("the line-up of an official raid is FDCP's: Accord writes none and shows none of its own; other events have Accord's", function()
		install()
		local key = raid()
		theirs(key, "1t1-00000A0A")
		eq(GE():Standing(key).line, true)
		truthy(A().Integrations:SetSource("raid", "fdcp"))
		isNil(GE():Lineup(key)) isNil(GE():Standing(key).line)
		eq(select(2, GE():SaveLineup(key, "1h1-00000D0D")), "source")
		eq(S():Get(SET, "L:" .. key).p, "1t1-00000A0A", "the one held stays")
		open(key)
		eq(model().access, "fdcp")
		eq(select(2, LM().Move(key, DAN, 1)), "authority") falsy(P().frame.save:IsShown())
		contains(words(P().frame.groups), "FDCP makes the line-up of this raid.") contains(words(P().frame.groups), "FDCP gives no night for this day")
		local run, dungeon = come("m", ME, 2), come("o", OFF, 2, { c = "dungeon", i = 289, m = 5 })
		for _, k in ipairs({ run, dungeon }) do eq(LM().Access(C().Model(k)), "edit") truthy(LM().Move(k, EVE, 1)) truthy(LM().Save(k).rec) end
		Mock.Advance(5)
		truthy(A().Integrations:SetSource("raid", "accord"))
		eq(GE():Standing(key).rows[ANN].group, 1, "it is back with Accord as the source")
	end)

	it("its night is shown when it is of the day of the event, and FDCP is only read", function()
		install()
		local key = raid()
		truthy(A().Integrations:SetSource("raid", "fdcp"))
		night = { date = A().Dates.IsoStamp(GE():Event(key).s):sub(1, 10), raid = { "Ann-TestRealm", "Dan-TestRealm" }, bench = { "Eve-TestRealm" } }
		eq(puts(function() open(key) end), 0) eq(wrote, 0)
		local f = P().frame
		contains(words(f.groups), "In the raid (2)") contains(words(f.groups), "Bench (1)") truthy(cellOf("Ann")) truthy(cellOf("Eve"))
		night.date = "2020-01-01"
		V():Draw()
		isNil(cellOf("Ann"))
	end)

	it("the card of an official raid tells the officer what FDCP does not see, and who was excused", function()
		local key = raid()
		local function facts() local out = {} for _, x in ipairs(C().Facts(C().Model(key))) do out[#out + 1] = x.text end return table.concat(out, " | ") end
		lacks(facts(), "FDCP")
		truthy(A().Integrations:SetSource("raid", "fdcp"))
		change(EVE, key, { a = "w", p = "nil" })
		contains(facts(), "FDCP does not see these sign-ups.") contains(facts(), "Excused: Eve")
		C().away = nil
		absent(HAL)
		contains(facts(), "Excused: Eve, Hal")
		key = come("m", ME, 2)
		lacks(facts(), "FDCP")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the ways to place a player: click, menu, drag", function()
	before_boot(setup())

	it("a click chooses the name, a click on a place puts it there; the same name again lets it go", function()
		local key = raid()
		open(key)
		cellOf("Ann", P().frame.free):Click()
		eq(P().chosen, ANN) truthy(cellOf("Ann", P().frame.free).selection:IsShown()) contains(said(P().frame.say), "Ann: now choose a place.")
		cellOf("Dan", P().frame.free):Click() eq(P().chosen, DAN, "another name takes over")
		free(2):Click()
		eq(group(2), "Dan") isNil(P().chosen)
		cellOf("Dan"):Click() cellOf("Dan"):Click() isNil(P().chosen)
		cellOf("Dan"):Click() free(0):Click() eq(group(0), "Dan")
		contains(said(cellOf("Dan").name), "1. Dan")
	end)

	it("the menu has the groups with their count, the reserve, out, the roles of the class; a full group is not there", function()
		local key = raid()
		open(key)
		local function menu(name, c)
			local b = cellOf(name, c)
			Mock.RunScript(b, "OnClick", "RightButton")
			local out = {}
			for _, it in ipairs(A().Widgets.Menu.frame.items) do out[#out + 1] = it.text out[it.text] = it end
			return out
		end
		local m = menu("Ann", P().frame.free)
		eq(m[1], "Ann") truthy(m["Group 1 (0/5)"]) truthy(m["Reserve"]) isNil(m["Not taken"]) isNil(m["Out of the line-up"], "she is not in it")
		m["Group 1 (0/5)"].onClick()
		eq(group(1), "Ann")
		m = menu("Ann")
		truthy(m["Group 1 (1/5)"].checked) truthy(m["tank"].checked) truthy(m["melee dps"]) isNil(m["healer"])
		m["melee dps"].onClick() eq(model().groups[1][1].role, "m")
		for _, c in ipairs({ DAN, EVE, BOB, FAY }) do LM().Move(key, c, 1) end
		LM().Move(key, HAL, 2) V():Draw()
		isNil(menu("Hal")["Group 1 (5/5)"])
		menu("Ann")["Out of the line-up"].onClick() eq(group(1), "Dan Eve Bob Fay")
	end)

	it("a name that is dragged falls on the place under the mouse; elsewhere nothing happens; on the list of who is not placed it is out", function()
		local key = raid()
		open(key)
		local f = P().frame
		-- the pointer goes to the middle of `over`, or to the corner of the screen, where there is nothing of the page
		local function point(over)
			if not over then Mock.MoveCursor(0, 0) return end
			local x, y = over:GetCenter()
			local s = over:GetEffectiveScale() / UIParent:GetEffectiveScale()
			Mock.MoveCursor(x * s, y * s)
			truthy(over:IsMouseOver(), "the pointer is on the place")
		end
		local function drag(from, over)
			Mock.RunScript(from, "OnDragStart", "LeftButton")
			truthy(P().ghost:IsShown())
			point(over)
			Mock.RunScript(from, "OnDragStop")
			falsy(P().ghost:IsShown())
		end
		drag(cellOf("Ann", f.free), free(2)) eq(group(2), "Ann")
		drag(cellOf("Dan", f.free), cellOf("Ann")) eq(group(2), "Ann Dan", "there is a free seat")
		drag(cellOf("Dan"), nil) eq(group(2), "Ann Dan")
		drag(cellOf("Dan"), f.free) eq(group(2), "Ann")
		Mock.RunScript(free(1), "OnDragStart", "LeftButton") isNil(P().dragged, "a free place is not dragged")
		Mock.RunScript(cellOf("Ann"), "OnDragStart", "LeftButton")
		P():Leave()
		isNil(P().dragged) falsy(P().ghost:IsShown(), "closed in the middle of a drag")
	end)
end)

describe("the keyboard", function()
	before_boot(setup())

	it("a name and a number, then Enter: the group, 0 the reserve, - out; without a number the first group with a seat", function()
		local key = raid()
		open(key)
		command("ann 2") contains(said(P().frame.suggest), "Ann: Group 2")
		enter()
		eq(group(2), "Ann") eq(P().frame.field:GetText(), "")
		command("DA") contains(said(P().frame.suggest), "Dan: Group 1") enter() eq(group(1), "Dan")
		command("dan 0") enter() eq(group(0), "Dan") eq(group(1), "")
		command("dan -") contains(said(P().frame.suggest), "Out of the line-up") enter() eq(group(0), "")
		command("zz 1") contains(said(P().frame.suggest), "No member has this name.") enter()
		eq(P().frame.field:GetText(), "zz 1", "what was written stays") contains(said(P().frame.say), "No member has this name.")
		command("ann 9") enter() eq(group(2), "Ann", "not taken is for runs")
	end)

	it("who did not sign up is found after who did, and is added by hand; Tab goes to the next name", function()
		local key = raid()
		open(key)
		command("Ha 1") enter()
		eq(group(1), "Hal") truthy(model().groups[1][1].hand)
		command("") contains(said(P().frame.suggest), "Write a name and a number, then Enter.")
		isNil(LM().Command(model(), "  "))
		local two = { free = { { char = "a", name = "Bea" }, { char = "b", name = "Ben" } }, groups = setmetatable({}, { __index = function() return {} end }), shown = 1 }
		eq(LM().Command(two, "be 1", 0).person.name, "Bea") eq(LM().Command(two, "be 1", 1).person.name, "Ben") eq(LM().Command(two, "be 1", 2).person.name, "Bea")
		Mock.RunScript(P().frame.field.edit, "OnTabPressed") eq(P().nth, 1)
	end)

	it("Shift+Enter saves", function()
		local key = raid()
		open(key)
		command("ann 1") enter()
		Mock.world.shift = true
		enter()
		Mock.world.shift = nil
		eq(GE():Lineup(key).p, "1t1-00000A0A")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("sizes and work", function()
	before_boot(setup())

	it("the largest line-up: eighty names, all added by hand, fit in the record; too many are refused in words, and the draft stays", function()
		local function text(n)
			local out = {}
			for i = 1, n do out[i] = ("%dh+%d-%08X"):format(i <= 40 and math.ceil(i / 5) or 0, 4440, 0x05000000 + i) end
			return table.concat(out, " ")
		end
		local rec = { id = "L:o" .. math.floor(evening(2) / DAY) .. ":Player-4440-05ABCDEF:12345", author = "Player-4440-05ABCDEF", rev = 9, time = GetServerTime(), p = text(80) }
		local bytes = A().Config.EstimateSize(rec)
		log(("the largest line-up, 80 names: %d bytes of %d"):format(bytes, GE().BYTES.L))
		truthy(bytes <= GE().BYTES.L, bytes)
		truthy(GE().ValidRecord(rec, S()))
		local key = come("o", OFF, 2)
		A().GuildKey:Data().lineups = { [key] = { p = text(140), seen = "none" } }
		open(key)
		falsy(P():Do("save")) contains(said(P().frame.say), "Too many names for one line-up.") truthy(LM().Draft(key))
	end)

	it("the lists beside are looked at over the frames, and nothing runs while the line-up is closed", function()
		local key = raid()
		local run, jobs = A().Executor.Run, 0
		A().Executor.Run = function(self, queue, label, ...) if label == "guild events line-up" then jobs = jobs + 1 end return run(self, queue, label, ...) end
		open(key)
		truthy(jobs >= 1)
		P():Leave()
		jobs = 0
		V():Changed() settle()
		eq(jobs, 0)
		A().Executor.Run = run
		eq(#Mock.errors, 0)
	end)

	it("an event that is deleted while its line-up is open closes the page", function()
		local key = come("o", ME, 2)
		open(key)
		truthy(GE():Delete(key))
		V():Changed() settle()
		isNil(P().key) truthy(V().frame.list:IsShown()) falsy(P().frame:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the narrow panel of the guild window", function()
	before_boot(setup{ narrow = true })

	it("players, groups and roles take turns; everything stands inside and works", function()
		local key = raid()
		truthy(V():Open(key)) size(400, 520) settle()
		truthy(C().frame.lineup:IsShown()) truthy(C().frame.strip:IsShown())
		C().frame.lineup:Click() settle()
		local f = P().frame
		truthy(f.parts:IsShown()) truthy(f.groups:IsShown()) falsy(f.free:IsShown()) falsy(f.roles:IsShown())
		f.parts.buttons.free:Click()
		truthy(f.free:IsShown()) falsy(f.groups:IsShown())
		cellOf("Ann", f.free):Click() eq(P().chosen, ANN)
		f.parts.buttons.groups:Click()
		free(1):Click() eq(group(1), "Ann", "the choice goes from one part to the other")
		for _, b in ipairs(cells(f.groups)) do local _, _, _, x = b:GetPoint() truthy(x + b:GetWidth() <= 400 - 2 * V().PAD + 1) end
		f.parts.buttons.roles:Click() truthy(f.roles:IsShown())
		command("dan 1") enter()
		f.save:Click()
		eq(GE():Lineup(key).p, "1t1-00000A0A 1h1-00000D0D")
		eq(#Mock.errors, 0)
	end)
end)
