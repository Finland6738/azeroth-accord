-- The paste of Raid-Helper makes a guild event (M32.11; SPEC-30 §10.2, Q294): the reader and the matching of M10.6 on the new events (every state, the
-- Discord name, the character's name, a hand match that stays on this computer); the paste opens the form with the title and the time, and the event is
-- made by the form, one official event and one line-up record with what was said on Discord; nobody writes another's answer, so those people show as
-- *From Discord* until they answer in Accord, and an organiser may place them; nothing goes into the game calendar and nothing into `raidev`; only who
-- may make official events; nothing with the switch off. The old reader and matching: test_raid_helper. Every name here is invented.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function C() return AzerothAccord.ScheduleCard end
local function F() return AzerothAccord.ScheduleForm end
local function FM() return AzerothAccord.ScheduleFormModel end
local function LM() return AzerothAccord.ScheduleLineupModel end
local function ER() return AzerothAccord.EventsRaidHelper end
local function RH() return AzerothAccord.RaidHelper end
local function Box() return AzerothAccord.RaidHelperBox end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ANN, DAN, FAY, GUS, HAL = "Player-1-00000A0A", "Player-1-00000D0D", "Player-1-00000F0F", "Player-1-00000606", "Player-1-00000707"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me", [ANN] = "Ann", [DAN] = "Dan", [FAY] = "Fay", [GUS] = "Gus", [HAL] = "Hal" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		M.club.fill.discord = true
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 60, class = "WARRIOR", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 60, class = "PRIEST", online = true },
			{ name = "Fay", rank = 3, guid = FAY, level = 60, class = "HUNTER" },
			{ name = "Gus", rank = 3, guid = GUS, level = 60, class = "WARRIOR" },
			{ name = "Hal", rank = 3, guid = HAL, level = 60, class = "PALADIN", discord = "hal_the_pal" },
		} }
		M.calendar.Set({})
	end
end

local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local function sign(char, key, more)
	local rec = { id = "S:" .. char .. ":" .. key, author = char, a = "c", s = 1, r = "r", p = GetServerTime() - 100, t = GE():Event(key).s, time = GetServerTime() - 5 }
	for k, v in pairs(more or {}) do if v == "nil" then rec[k] = nil else rec[k] = v end end
	return accept(rec)
end

local function size(w, h) local f = V().frame f:SetWidth(w) f:SetHeight(h or 600) Mock.RunScript(f, "OnSizeChanged") end
local function settle() Mock.Advance(2) end
local function names(list) local out = {} for i, p in ipairs(list) do out[i] = p.name end return table.concat(out, " ") end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function minute(t) return t - t % 60 end
local function startAt() return minute(GetServerTime()) + 2 * DAY + 3600 end

-- An export: Ann (tank, signed), Dan (healer, signed), Eve (late), Bob (bench), Fay (tentative), Gus (absence), Hal (by his Discord name), a stranger.
local function json(start, title)
	return ([==[{"id":"1234567890123456789","title":"%s","description":"x","startTime":%d,"endTime":%d,
"signUps":[
 {"name":"Ann","className":"Tank","specName":"Protection","roleName":"Tanks","status":"primary","position":1},
 {"name":"@Dan","className":"Priest","specName":"Holy","roleName":"Healers","status":"primary","position":2},
 {"name":"Eve","className":"Late","specName":"Combat","roleName":"Melee","status":"primary","position":3},
 {"name":"Bob","className":"Bench","specName":"Frost","roleName":"Ranged","status":"primary","position":4},
 {"name":"Fay","className":"Tentative","position":5},
 {"name":"Gus","className":"Absence","position":6},
 {"name":"Hal_The_Pal#0000","className":"Paladin","specName":"Retribution","roleName":"Melee","status":"primary","position":7},
 {"name":"Forestiero","className":"Mage","specName":"Frost","roleName":"Ranged","status":"primary","position":8}
]}]==]):format(title or "Notte di Naxx", start or startAt(), (start or startAt()) + 10800)
end

-- The paste, the form it opens, and its publication. Returns the key of the new event.
local function make(text, opts)
	local preview = ER().Check(text or json(), opts)
	truthy(preview)
	local d = FM().FromRaidHelper(preview)
	truthy(d)
	local r = FM().Submit(d)
	truthy(r.rec, tostring(r.why))
	return r.key, r, preview
end

local function writes()
	local n = 0
	for _ in pairs(Mock.calendar.writes or {}) do n = n + 1 end
	return n
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no paste, no draft, no box (the old import into the page Events left with M32.7b)", function()
		local preview, why = ER().Check(json())
		isNil(preview) eq(why, "off")
		falsy(ER().Can())
		isNil((FM().FromRaidHelper({ title = "x", start = 1, signups = {} })))
		local ok, reason = Box():Open()
		falsy(ok) eq(reason, "officer")
		isNil(Box().Import) isNil(Box().Events)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the paste (SPEC-30 §10.2)", function()
	before_boot(setup())

	it("reads the export with the old reader and the old matching: every state, the Discord name, the character's name, a stranger", function()
		local preview, event = ER().Check(json())
		truthy(preview, tostring(event))
		eq(preview.title, "Notte di Naxx")
		eq(#preview.signups, 7) eq(#preview.unmatched, 1) eq(preview.unmatched[1], "Forestiero")
		local by = {}
		for _, s in ipairs(preview.signups) do by[s.guid] = s end
		eq(by[ANN].state, "signed") eq(by[DAN].state, "signed") eq(by[EVE].state, "late") eq(by[BOB].state, "bench")
		eq(by[FAY].state, "tentative") eq(by[GUS].state, "absence") eq(by[HAL].state, "signed", "by his Discord name")
	end)

	it("what is not an export, and what is not a time, is refused as before, and nothing is written", function()
		local put, n = S().Put, 0
		S().Put = function(...) n = n + 1 return put(...) end
		eq(select(2, ER().Check("")), "empty") eq(select(2, ER().Check("hello")), "unknown") eq(select(2, ER().Check("{\"a\":")), "broken")
		eq(select(2, ER().Check(json(minute(GetServerTime()) - 20 * DAY))), "start")
		S().Put = put
		eq(n, 0)
	end)

	it("turns the sign-ups into the text h of a line-up: answer, role, character; the first who come, the last who do not", function()
		local preview = ER().Check(json())
		local text, n, left = ER().Discord(preview)
		eq(n, 7) eq(left, 0)
		eq(text, "ct1-00000A0A ch1-00000D0D cm1-00000707 lm1-00000E0E rr1-00000B0B tr1-00000F0F nm1-00000606")
		truthy(GE().Discord(text))
	end)

	it("the title is the export's, as long as an event's title may be and without game codes", function()
		eq(ER().Title("Naxx||"), "Naxx")
		eq(ER().Title("A|cffff0000red|r night"), "Acffff0000redr night")
		local long = ("x"):rep(80)
		eq(#ER().Title(long), GE().TITLE_MAX)
		eq(ER().Title("  Éra  del  Lich "), "Éra del Lich")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the paste makes one official event, and the line-up record says who was on Discord", function()
	before_boot(setup())

	it("the form is filled with the title and the time; nothing is written before Publish", function()
		local preview = ER().Check(json())
		local put, n = S().Put, 0
		S().Put = function(...) n = n + 1 return put(...) end
		local d = FM().FromRaidHelper(preview)
		S().Put = put
		eq(n, 0)
		eq(d.title, "Notte di Naxx") eq(d.kind, "o") eq(d.discord.n, 7)
		eq(FM().ParseStart(d.day, d.time), preview.start)
		isNil(FM().Problem(d), "the first place of the list is a place")
		FM().SetKind(d, "m") eq(d.kind, "o", "an event from Raid-Helper stays official")
	end)

	it("publishing makes the event and one line-up record; the answers of Discord are not places and not sign-ups", function()
		local key, r = make()
		eq(r.discord, true) eq(key:sub(1, 1), "o")
		local e = GE():Event(key)
		eq(e.n, "Notte di Naxx") eq(e.c, "raid")
		local line = GE():Lineup(key)
		eq(line.p, "") eq(#GE().Discord(line.h), 7)
		eq(next(GE():SignUps(key)), nil, "nobody's answer is written")
		local st = GE():Standing(key)
		eq(#st.places, 0) eq(#st.reserve, 0)
		eq(writes(), 0, "no write into the game calendar")
		local n = 0
		for _ in pairs(S():Records("raidev")) do n = n + 1 end
		eq(n, 0, "nothing in raidev")
		isNil(RH().Import, "the old import into raidev is gone (M32.7b)")
	end)

	it("the same paste twice makes two events: the officer chose to publish both", function()
		local a = make()
		local b = make()
		falsy(a == b)
	end)

	it("a refused form keeps what was pasted; a title that is too long is cut to what an event holds", function()
		local preview = ER().Check(json(nil, ("Naxx "):rep(30)))
		local d = FM().FromRaidHelper(preview)
		eq(#d.title <= GE().TITLE_MAX, true)
		d.day = "2001-01-01"
		local r = FM().Submit(d)
		isNil(r.rec) eq(r.why, "start")
		truthy(d.discord)
	end)

	it("too many for the record: the last answers are left out and counted", function()
		local preview = ER().Check(json())
		local fat = { signups = {}, title = "x", start = preview.start }
		for i = 1, 80 do fat.signups[i] = { guid = ("Player-4521-%08X"):format(0xA0000 + i), state = i % 5 == 0 and "absence" or "signed", role = "melee" } end
		local text, n, left = ER().Discord(fat)
		truthy(#text <= ER().MAX_BYTES) eq(n + left, 80) truthy(left > 0)
		truthy(not text:find("n"), "who do not come are the first to go")
		local rec = { id = "L:o" .. math.floor(preview.start / DAY) .. ":" .. OFF .. ":1", author = OFF, rev = 1, time = GetServerTime(), p = "", h = text }
		truthy(GE().Discord(text), "h")
		truthy(A().Config.EstimateSize(rec) <= GE().BYTES.L, tostring(A().Config.EstimateSize(rec)))
		truthy(GE().ValidRecord(rec))
		local places = {}   -- and a line-up of 40 places, written later, still fits the same record
		for i = 1, 40 do places[i] = ("%d%s+4521-%08X"):format(math.ceil(i / 5), "m", 0xA0000 + i) end
		rec.p = table.concat(places, " ")
		truthy(GE().ValidRecord(rec), "40 places and what was said on Discord: " .. A().Config.EstimateSize(rec))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who may paste", function()
	before_boot(setup{ rank = 3 })

	it("a member who may not make official events cannot", function()
		falsy(ER().Can())
		eq(select(2, ER().Check(json())), "officer")
		isNil((FM().FromRaidHelper({ title = "x", start = startAt(), signups = {} })))
		eq(select(2, Box():Open()), "officer")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("From Discord, until the player answers (EVT-06)", function()
	before_boot(setup())

	it("the card lists them for everybody with their answer, and a player who answers is not in the list any more", function()
		local key = make()
		truthy(V():Open(key)) size(1100) settle()
		local m = C().Model(key)
		eq(names(C().DiscordPeople(m)), "Ann Dan Hal Eve Bob Fay Gus")
		local list
		for _, l in ipairs(C().People(m).more) do if l.id == "discord" then list = l end end
		truthy(list) eq(list.title, "From Discord") eq(list.icon, "forum") eq(#list.people, 7)
		eq(list.people[1].text, "Coming") eq(list.people[4].text, "Late") eq(list.people[7].text, "Not coming")
		sign(ANN, key, { r = "t", s = 3 })
		m = C().Model(key)
		eq(names(C().DiscordPeople(m)), "Dan Hal Eve Bob Fay Gus")
		sign(GUS, key, { a = "n", p = "nil" })
		eq(#C().Model(key).discord, 5)
		-- the others did not answer: nothing was counted for them
		eq(#GE():Standing(key).places, 1)
	end)

	it("a player who has not answered reads on their own card what was said for them on Discord", function()
		local me = A().Compat.Player.Name():match("^([^%-]+)")
		local key = make((json():gsub('"name":"Gus"', '"name":"' .. me .. '"')))
		truthy(V():Open(key)) size(1100) settle()
		local m = C().Model(key)
		local status = C().Status(m)
		contains(status.text, "From Discord: Not coming. Answer here to confirm.")
		eq(status.icon, "forum")
		truthy(GE():Sign(ME, key, { a = "c", s = 1, r = "r", n = "" }))
		contains(C().Status(C().Model(key)).text, "You have a place")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the organiser places them", function()
	before_boot(setup())

	local function open(key)
		truthy(V():Open(key)) size(1100) settle()
		truthy(AzerothAccord.ScheduleLineup:Open(key))
		settle()
	end

	it("they are in the list of who is not placed, with their role; a move puts them in a group, by hand, with the role of Discord", function()
		local key = make()
		open(key)
		local model = LM().Model(key)
		eq(names(model.free), "Ann Dan Hal Eve Bob Fay Gus")
		eq(model.free[1].role, "t") eq(model.free[2].role, "h") eq(model.free[4].role, "m")
		truthy(model.free[1].discord)
		truthy(LM().Move(key, ANN, 1)) truthy(LM().Move(key, DAN, 1)) truthy(LM().Move(key, EVE, 0))
		model = LM().Model(key)
		eq(names(model.groups[1]), "Ann Dan") eq(model.groups[1][1].role, "t") eq(model.groups[1][2].role, "h")
		eq(names(model.free), "Hal Bob Fay Gus")
		local saved = LM().Save(key)
		truthy(saved.rec, tostring(saved.why))
		eq(GE():Lineup(key).p, "1t+1-00000A0A 1h+1-00000D0D 0m+1-00000E0E")
		eq(#GE().Discord(GE():Lineup(key).h), 7, "a new save keeps what was said on Discord")
		local st = GE():Standing(key)
		eq(st.rows[ANN].group, 1) eq(st.rows[ANN].hand, true) eq(st.rows[ANN].left, nil)
		-- placed, they still read From Discord on the card
		local people = C().People(C().Model(key))
		eq(people.roles[1].people[1].text:find("From Discord", 1, true) ~= nil, true)
	end)

	it("Fill by role takes who said they come, and no one who did not", function()
		local key = make()
		open(key)
		truthy(LM().Fill(key))
		local model = LM().Model(key)
		local placed = {}
		for g = 0, 9 do for _, p in ipairs(model.groups[g]) do placed[p.name] = true end end
		truthy(placed.Ann and placed.Dan and placed.Hal and placed.Eve)
		falsy(placed.Gus) falsy(placed.Fay)
	end)

	it("who has no answer and was not on Discord is still on the list of the silent", function()
		-- the roster has no season: nobody is silent, so the list is empty and the Discord people are not counted twice
		local key = make()
		open(key)
		eq(#LM().Model(key).silent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a hand match stays on this computer", function()
	before_boot(setup())

	it("a name that matched nobody is matched to a member, and the next paste knows it", function()
		local preview = ER().Check(json())
		eq(preview.unmatched[1], "Forestiero")
		eq(select(2, ER().Learn("", "Hal")), "name") eq(select(2, ER().Learn("Forestiero", "Nobody")), "member")
		truthy(ER().Learn("Forestiero", "Gus"))
		preview = ER().Check(json())
		eq(#preview.unmatched, 0) eq(#preview.signups, 7, "Gus signed up twice: his account counts once") eq(preview.twice, 1)
		local sent = 0
		for id in pairs(S():Records("raidev")) do sent = sent + 1 end
		eq(sent, 0)
		local data = A().GuildKey:Data().raidHelper
		eq(data.manual.forestiero, GUS)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the box of the paste", function()
	before_boot(setup())

	it("an officer pastes, checks, matches a name by hand and makes the event: the form opens, then the card says how many came from Discord", function()
		truthy(Box():Open())
		local f = Box().frame
		truthy(f.make:IsShown()) isNil(f.import) falsy(f.matchRow:IsShown())
		f.edit:SetText(json())
		local preview = Box():Check()
		truthy(preview)
		truthy(f.make:IsEnabled()) truthy(f.matchRow:IsShown())
		local lines = table.concat(Box().PreviewLines(preview), "\n")
		contains(lines, "Notte di Naxx") contains(lines, "Members matched: 7") contains(lines, "Forestiero")
		-- by hand
		eq(f.unmatched:Selected(), "Forestiero")
		f.member:SetText("Nobody")
		falsy(Box():Match()) contains(f.status:GetText(), "No member")
		f.member:SetText("Fay")
		truthy(Box():Match())
		falsy(f.matchRow:IsShown(), "all matched")
		-- the old text of the box is still there and checked again
		truthy(f.make:IsEnabled())
		truthy(Box():Make())
		falsy(f:IsShown(), "the box is gone, with the text")
		local d = F().draft
		truthy(d) eq(d.title, "Notte di Naxx") eq(d.discord.n, 7)
		local ok, key = F():Submit()
		truthy(ok, tostring(key))
		eq(V().key, key)
		contains(C().done.text, "7 sign-ups from Discord")
		falsy(F().draft)
		eq(#ER().Of(key), 7)
	end)

	it("the box says why a text is refused, and a refusal leaves nothing", function()
		truthy(Box():Open())
		local f = Box().frame
		f.edit:SetText("nothing")
		isNil((Box():Check()))
		contains(f.status:GetText(), "not a Raid-Helper event export")
		falsy(f.make:IsEnabled())
		eq(select(2, Box():Make()), "check")
	end)

	it("the button of the page is there for who may make official events", function()
		A().Shell:OpenView("schedule") settle() size(1100) settle()
		truthy(V().frame.paste:IsShown())
	end)
end)
