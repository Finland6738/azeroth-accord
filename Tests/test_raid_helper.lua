-- Raid-Helper events from Discord (M10.6; SPEC-14 §6; SPEC-30 §10.2; ADR 0022 points 13-14 as ADR 0049 left them): the reader of the pasted JSON
-- and CSV (every state, unknown fields ignored, broken, unknown and oversized text refused, nothing run); the matching by Discord name across alts
-- and the hand match, kept on this computer only. The paste that makes a guild event is in Tests/test_events_raidhelper.lua; the import into the
-- old page Events, the record H: of `raidev` and the write into the game calendar left with M32.7b.
-- Every name here is invented.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function R() return AzerothAccord.RaidHelper end
local function T() return AzerothAccord.RaidHelperText end

local ME = "Player-1-0000A001"
local TILDA, ORSO, PASTELLO = "Player-1-0000B001", "Player-1-0000B002", "Player-1-0000B003"
local NUVOLA, RUGGINE, CAPITANO = "Player-1-0000B004", "Player-1-0000B005", "Player-1-0000B006"
local QUERCIA, MUSCHIO, OFF = "Player-1-0000B007", "Player-1-0000B008", "Player-1-0000B009"
local DAY = 86400

local function minute(t) return t - t % 60 end

local MEMBERS = {
	{ name = "Tilda", class = "WARRIOR", rank = 3, guid = TILDA },
	{ name = "Orsetto", class = "MAGE", rank = 3, guid = ORSO },
	{ name = "Pastello", class = "PRIEST", rank = 3, guid = PASTELLO },
	{ name = "Nuvola", class = "DRUID", rank = 3, guid = NUVOLA },
	{ name = "Ruggine", class = "ROGUE", rank = 3, guid = RUGGINE, discord = "rusty_r" },
	{ name = "Capitano", class = "PALADIN", rank = 3, guid = CAPITANO },
	{ name = "Quercia", class = "HUNTER", rank = 3, guid = QUERCIA },
	{ name = "Muschio", class = "SHAMAN", rank = 3, guid = MUSCHIO },
	{ name = "Ufficiale", class = "PALADIN", rank = 1, guid = OFF },
}

local function setup(myRank, members)
	return function(M)
		M.features = { season = true }
		M.club.fill.discord = true
		M.guild.Set{ name = "Accord", myRank = myRank or 1, members = members or MEMBERS }
	end
end

local function ready()
	Mock.Advance(15)
	local t = GetServerTime()
	for _, g in ipairs({ ORSO, PASTELLO }) do
		S():Records("accounts")[g] = { id = g, author = g, rev = 1, time = t, token = "TO", chars = { { guid = ORSO }, { guid = PASTELLO } } }
	end
	S():Records("contacts")[ORSO] = { id = ORSO, author = ORSO, rev = 1, time = t, account = "TO", discord = "orso" }
	S():Records("contacts")[NUVOLA] = { id = NUVOLA, author = NUVOLA, rev = 1, time = t, account = "TN", discord = "cloudy.n" }
	A().Accounts:MarkDirty()
end

local function startAt() return minute(GetServerTime()) + 2 * DAY end

local function json(start, id)
	return ([==[{"id":"%s","title":"Notte di Naxx","description":"whatever","leaderName":"Capo","startTime":%d,"endTime":%d,
"classes":[{"name":"Tank","specs":[{"name":"Protection"}]}],"roles":[],"someNewField":{"a":[1,2.5,-3e2,{"b":null,"c":false}]},
"signUps":[
 {"name":"Tilda","userId":"100000000000000001","className":"Tank","specName":"Protection","roleName":"Tanks","status":"primary","position":1,"entryTime":1,"extra":true},
 {"name":"@Orso","className":"Priest","specName":"Holy","roleName":"Healers","status":"primary","position":2},
 {"name":"cloudy.n","className":"Late","specName":"Restoration","roleName":"Healers","status":"primary","position":3},
 {"name":"Rusty_R#0000","className":"Bench","specName":"Combat","roleName":"Melee","status":"primary","position":4},
 {"name":"Capitano","className":"Tentative","position":5},
 {"name":"Quercia","className":"Absence","position":6},
 {"name":"Forestiero","className":"Mage","specName":"Frost","roleName":"Ranged","status":"primary","position":7}
]}]==]):format(id or "1234567890123456789", start, start + 10800)
end

-- What the paste of `text` says (RaidHelper:Preview over the reader).
local function preview(text, opts)
	local ev, why = T().Parse(text)
	if not ev then return nil, why end
	return R():Preview(ev, opts)
end

local function names(list)
	local out = {}
	for i, n in ipairs(list) do out[i] = (n:match("^([^%-]+)")) end
	table.sort(out)
	return table.concat(out, ",")
end

local function signup(p, guid)
	for _, s in ipairs(p.signups) do
		if s.guid == guid then return s end
	end
	return nil
end

describe("reading an export", function()
	before_boot(setup(1))

	it("reads the title, the start and every state of a JSON export, ignoring what it does not know", function()
		local ev = T().Parse(json(1800000000))
		truthy(ev)
		eq(ev.format, "json"); eq(ev.id, "1234567890123456789"); eq(ev.title, "Notte di Naxx"); eq(ev.start, 1800000000)
		eq(#ev.signups, 7)
		local s = ev.signups
		eq(s[1].name, "Tilda"); eq(s[1].state, "signed"); eq(s[1].role, "tank"); eq(s[1].spec, "PROTECTION")
		isNil(s[1].class, "a Tank row names no class")
		truthy(s[1].classes.WARRIOR); truthy(s[1].classes.PALADIN); isNil(s[1].classes.MAGE)
		eq(s[2].class, "PRIEST"); eq(s[2].role, "healer"); eq(s[2].spec, "HOLY")
		eq(s[3].state, "late"); eq(s[4].state, "bench"); eq(s[5].state, "tentative"); eq(s[6].state, "absence")
		isNil(s[5].role)
	end)

	it("knows queued and secondary sign-ups, milliseconds, and the spec's own role", function()
		local ev = T().Parse([==[{"title":"A\u0000b | c","startTime":1800000000000,"signUps":[
			{"name":"Due","className":"Druid","specName":"Guardian","status":"secondary"},
			{"name":"Uno","className":"Warrior","specName":"Protection1","status":"queued"},
			{"className":"Mage"}, "text"]}]==])
		truthy(ev)
		eq(ev.start, 1800000000); isNil(ev.id)
		eq(ev.title, "A b || c", "control characters out, | doubled")
		eq(ev.ignored, 2)
		eq(ev.signups[1].name, "Uno", "the primary sign-ups first"); eq(ev.signups[1].state, "bench")
		eq(ev.signups[1].spec, "PROTECTION"); eq(ev.signups[1].role, "tank")
		eq(ev.signups[2].spec, "FERAL"); eq(ev.signups[2].role, "tank"); falsy(ev.signups[2].primary)
	end)

	it("cuts a long text at 64 characters, never inside a character", function()
		local ev = T().Parse(('{"title":"%s","startTime":1800000000,"signUps":[]}'):format(("é"):rep(100)))
		eq(ev.title, ("é"):rep(64))
	end)

	it("reads a CSV export by its header, with quotes and other columns", function()
		local ev = T().Parse('Name;Class;Spec;Role;Status;Note\r\nTilda;Warrior;Arms;Melee;;"yes; ""sure"""\r\n' ..
			'"Orso";Priest;Shadow;Ranged;Tentative;x\r\n\r\nQuercia;Absence;;;;\r\n;Mage;;;;\r\n')
		truthy(ev)
		eq(ev.format, "csv"); isNil(ev.title); isNil(ev.start)
		eq(#ev.signups, 3); eq(ev.ignored, 1)
		eq(ev.signups[1].state, "signed"); eq(ev.signups[1].class, "WARRIOR"); eq(ev.signups[1].spec, "ARMS")
		eq(ev.signups[2].state, "tentative"); eq(ev.signups[2].role, "ranged")
		eq(ev.signups[3].state, "absence")
		local comma = T().Parse("discord name,state\nNuvola,late")
		eq(comma.signups[1].state, "late")
	end)

	it("takes a pipe the edit box doubled", function()
		local ev = T().Parse('{"title":"A || B","startTime":1800000000,"signUps":[]}')
		eq(ev.title, "A || B")
	end)

	it("refuses broken, unknown and oversized text with the reason, and runs nothing", function()
		local function why(text)
			local ev, reason = T().Parse(text)
			isNil(ev, tostring(text):sub(1, 40))
			return reason
		end
		eq(why(""), "empty"); eq(why("  \n "), "empty"); eq(why(nil), "empty")
		eq(why('{"title":"x","signUps":['), "broken")
		eq(why('{"title":"x","signUps":[]} and more'), "broken")
		eq(why('{"title":"x","signUps":[],}'), "broken")
		eq(why('{"title":"x\nx","signUps":[]}'), "broken")
		eq(why('{"title":"\\ud800","signUps":[]}'), "broken")
		eq(why('{"title":os.exit(),"signUps":[]}'), "broken")
		eq(why('{"title":"x"}'), "unknown")
		eq(why('{"signUps":[]}'), "unknown")
		eq(why('{"title":"x","signUps":{"a":1}}'), "unknown")
		eq(why('{"title":"x","signUps":[{"userId":"1"}]}'), "unknown")
		eq(why('[1,2]'), "unknown")
		eq(why("<html><body></body></html>"), "unknown")
		eq(why("os.exit() -- run me"), "unknown")
		eq(why("a,b,c\n1,2,3"), "unknown")
		eq(why("Name,Note\nTilda,x"), "unknown")
		eq(why("Name,Role\n"), "unknown")
		eq(why('Name,Role\n"Tilda,Tank'), "broken")
		eq(why("Name,Role\nTilda,Tank,extra"), "broken")
		eq(why(("x"):rep(T().MAX_TEXT + 1)), "long")
		eq(why('{"title":"x","signUps":[],"a":' .. ("["):rep(9) .. ("]"):rep(9) .. "}"), "deep")
		truthy(T().Parse('{"title":"x","signUps":[],"a":' .. ("["):rep(7) .. ("]"):rep(7) .. "}"))
		local many = {}
		for i = 1, 201 do many[i] = ('{"name":"N%d"}'):format(i) end
		eq(why('{"title":"x","signUps":[' .. table.concat(many, ",") .. "]}"), "many")
		local rows = { "Name,Role" }
		for i = 1, 201 do rows[#rows + 1] = "N" .. i .. ",Tank" end
		eq(why(table.concat(rows, "\n")), "many")
	end)

	it("takes the spaces off the end in linear time, also after a long run of spaces inside (RAID-06)", function()
		eq(T().TrimEnd("a b \t\n ", true), "a b")
		eq(T().TrimEnd("a b \t ", false), "a b \t")
		eq(T().TrimEnd("   ", true), "")
		eq(T().Clean("  Tilda  "), "Tilda")
		local text = "Name,Role\nTilda,Tank" .. (" "):rep(60000) .. "x\n   "
		local t0 = Mock.RealClock()
		T().Parse(text)
		eq(Mock.RealClock() - t0 < 1, true, "no quadratic scan")
	end)
end)

describe("matching", function()
	before_boot(setup(1))

	it("matches by hand, Discord name and character name, to the character of the account with the class", function()
		ready()
		local start = startAt()
		local p = preview(json(start))
		truthy(p)
		eq(#p.signups, 6)
		eq(names(p.unmatched), "Forestiero")
		eq(p.id, "1234567890123456789"); eq(p.title, "Notte di Naxx"); eq(p.start, start)
		eq(signup(p, TILDA).state, "signed", "by character name")
		local e = signup(p, PASTELLO)
		eq(e.state, "signed", "the priest of Orsetto's account"); eq(e.role, "healer"); eq(e.class, "PRIEST")
		isNil(signup(p, ORSO))
		eq(signup(p, NUVOLA).state, "late", "by the shared Discord name")
		eq(signup(p, RUGGINE).state, "bench", "by the game's Discord name")
		eq(signup(p, CAPITANO).state, "tentative"); eq(signup(p, QUERCIA).state, "absence")
		eq(signup(p, TILDA).class, "WARRIOR", "a Tank row takes the member's class")
	end)

	it("counts an account once, and matches nobody with a name of two accounts", function()
		ready()
		S():Records("contacts")[MUSCHIO] = { id = MUSCHIO, author = MUSCHIO, rev = 1, time = GetServerTime(), account = "TM", discord = "cloudy.n" }
		local p = preview("Name,Class\norso,Mage\nPastello,Priest\ncloudy.n,Druid", { title = "Doppio", start = startAt() })
		eq(#p.signups, 1); eq(p.signups[1].guid, ORSO); eq(p.twice, 1)
		eq(p.ambiguous, 1); eq(names(p.unmatched), "cloudy.n")
	end)

	it("needs a title and a start for a CSV, and refuses an old date", function()
		ready()
		local _, why = preview("Name,Role\nTilda,Tank")
		eq(why, "title")
		_, why = preview("Name,Role\nTilda,Tank", { title = "Serata" })
		eq(why, "start")
		_, why = preview("Name,Role\nTilda,Tank", { title = "Serata", start = GetServerTime() - 3 * DAY })
		eq(why, "start")
		local start = startAt()
		local p = preview("Name,Role\nTilda,Tank", { title = "Serata", start = start })
		eq(p.title, "Serata"); eq(p.start, start); isNil(p.id)
	end)

	it("reads the start in the realm's clock", function()
		ready()
		local now = GetServerTime()
		C_DateAndTime = C_DateAndTime or {}
		local old = C_DateAndTime.GetCurrentCalendarTime
		C_DateAndTime.GetCurrentCalendarTime = function()
			local d = date("!*t", now + 3600)
			return { year = d.year, month = d.month, monthDay = d.day, hour = d.hour, minute = d.min }
		end
		local start = startAt()
		eq(R().RealmStart(start), start + 3600)
		C_DateAndTime.GetCurrentCalendarTime = old
	end)

	it("remembers a hand match on this computer only, and forgets it when the character left the guild", function()
		ready()
		local ok, why = R().Learn("Forestiero", "Nessuno")
		falsy(ok); eq(why, "member")
		ok, why = R().Learn("", "Muschio")
		falsy(ok); eq(why, "name")
		truthy(R().Learn("Forestiero", "Muschio"))
		eq(A().GuildKey:Data().raidHelper.manual.forestiero, MUSCHIO)
		eq(signup(preview(json(startAt())), MUSCHIO).state, "signed", "the next paste takes it")
		local function has(t)
			if type(t) ~= "table" then return tostring(t):find("forestiero") ~= nil end
			for k, v in pairs(t) do
				if has(k) or has(v) then return true end
			end
			return false
		end
		falsy(has(A().GuildKey:Data().store), "nothing of it in a synced record")
		falsy(has(A().Backup:Content()))
		for _, l in ipairs(R():DebugLines()) do falsy(l:lower():find("forestiero")) end
		local rest = {}
		for _, m in ipairs(MEMBERS) do
			if m.guid ~= MUSCHIO then rest[#rest + 1] = m end
		end
		Mock.guild.Set{ name = "Accord", myRank = 1, members = rest }
		Mock.Advance(15)
		R():Prune()
		isNil(A().GuildKey:Data().raidHelper.manual.forestiero)
	end)

	it("drops the names of the old imports that an older version kept for the old page", function()
		ready()
		A().GuildKey:Data().raidHelper = { manual = {}, imports = { ["55"] = { unmatched = { "Forestiero" }, at = 1, start = 1 } } }
		eq(R():Prune(), 1)
		isNil(A().GuildKey:Data().raidHelper.imports)
		eq(R():Prune(), 0)
	end)
end)
