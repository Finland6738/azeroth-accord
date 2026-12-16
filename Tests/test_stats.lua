-- The stat priorities of the set `buildkit` and the Stats page (M18.11; SPEC-24 §7.3, §9; ADR 0034): the shape and the
-- limits of a priority (keys, relations, notes; a key a newer client adds is read as it is); only officers write it;
-- conflicts; the stat names from the client's own global strings, else Accord's word; the page with its bands and
-- relations in symbol and words; the officers' editor (add, move up, move down, remove, relation, note); a priority
-- written by an officer shows in the same order with the same relations on another client, named in that client's
-- language (the criterion); a `v0.18` client receives nothing of it.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function K() return AzerothAccord.BuildKit end
local function BS() return AzerothAccord.BuildsShell end
local function V() return AzerothAccord.StatsView end
local function E() return AzerothAccord.StatsEditor end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end

local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true, buildkit = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end

local function prio(fields)
	local r = { id = "P:WARRIOR:FURY:raid", author = OFF, rev = 1, time = now(), note = "Raid buffs assumed.",
		s = { "HIT>:up to 9%", "STR>=", "CRIT=", "AGI>", "STA" } }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function check(rec, sender, dist)
	return select(2, S():Check("buildkit", rec, { sender = sender or "Officer", dist = dist or "GUILD" }))
end
local function accept(rec, sender) return S():Accept("buildkit", rec, { sender = sender or "Officer", dist = "GUILD" }) end

local function rows(list)
	local out = {}
	for i, r in ipairs(list) do out[i] = { key = r[1], rel = r[2], note = r[3] } end
	return out
end

-- The fullest priority: 12 stats, 20-byte notes, the note at its longest.
local function fullRows()
	local out = {}
	for i = 1, K().STATS_MAX do
		out[i] = { key = K().STATS[i], rel = ({ ">", ">=", "=" })[i % 3 + 1], note = ("n"):rep(20) }
	end
	return out
end
local FULL_NOTE = ("n"):rep(49) .. "\n" .. ("n"):rep(49) .. "\n" .. ("n"):rep(49) .. "\n" .. ("n"):rep(50)

---------------------------------------------------------------------------------------------------------------------
describe("the shape of a stat priority (BKT-10, SPEC-24 §7.3)", function()
	before_boot(setup(3))

	it("accepts a well formed priority, a removal and a key a newer client adds, and refuses every bad field", function()
		eq(check(prio()), nil)
		eq(check(prio({ note = "", s = { "SP" } })), nil, "one stat, no note")
		eq(check(prio({ id = "P:HUNTER:BEAST_MASTERY:level" })), nil)
		eq(check(prio({ s = { "MASTERY>", "STR" } })), nil, "a key this client does not know is read as it is")
		eq(check({ id = "P:WARRIOR:FURY:raid", author = OFF, rev = 2, time = now(), del = true }), nil)
		for _, bad in ipairs({
			{ id = "P:WARRIOR:FURY:dungeon" }, { id = "P:WARRIOR:FROST:raid" }, { id = "P:MONK:FURY:raid" }, { id = "P:1" },
			{ s = {} }, { s = "STR" }, { s = { "STR>", "AGI>" } }, { s = { "STR", "AGI" } }, { s = { "STR>", "STR" } },
			{ s = { "str" } }, { s = { "STR<", "AGI" } }, { s = { "STR=>", "AGI" } }, { s = { "STR>>", "AGI" } },
			{ s = { "STR:" } }, { s = { "STR:" .. ("x"):rep(21) } }, { s = { "STR:a|b" } }, { s = { "STR:a\nb" } },
			{ s = { "ABCDEFGHIJKLM" } }, { s = { "STR", x = "AGI" } },
			{ note = ("n"):rep(201) }, { note = "1\n2\n3\n4\n5" }, { note = "a|cff" },
			{ title = "x" }, { g = { "1:1" } }, { del = true },
		}) do
			local s_ = bad.s
			if type(s_) == "table" and #s_ == 0 and next(s_) == nil then s_ = "{}" end
			eq(check(prio(bad)), "owner", "refused: " .. tostring(next(bad)) .. " " .. tostring(type(s_) == "table" and table.concat(s_, " ") or s_))
		end
		local thirteen = {}
		for i = 1, 13 do thirteen[i] = "K" .. i .. (i < 13 and ">" or "") end
		eq(check(prio({ s = thirteen })), "owner", "13 stats")
	end)

	it("keeps the fullest priority under its limit of 1024 bytes", function()
		local s = {}
		for i, r in ipairs(fullRows()) do s[i] = K().StatText({ key = r.key, rel = i < 12 and r.rel or "", note = r.note }) end
		local full = prio({ note = FULL_NOTE, s = s })
		local bytes = A().Config.EstimateSize(full)
		T.log(("buildkit: the fullest stat priority is %d B (limit %d)"):format(bytes, K().PRIO_BYTES))
		truthy(bytes <= K().PRIO_BYTES, "fullest " .. bytes)
		eq(check(full), nil)
		T.log(("buildkit: a typical stat priority is %d B"):format(A().Config.EstimateSize(prio())))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who writes a stat priority (BKT-09)", function()
	before_boot(setup(3))

	it("takes an officer's, refuses a member's and a member's forgery, and gives a member no edit button", function()
		eq(check(prio()), nil)
		eq(check(prio({ author = BOB }), "Officer"), nil, "an officer relays any author")
		eq(check(prio({ author = BOB }), "Bob"), "authority")
		eq(check(prio(), "Bob"), "authority", "a forged officer's author")
		eq(select(2, K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "STR" } }) })), "authority")
		truthy(accept(prio()))
		BS():SetAll("WARRIOR", "raid", "FURY")
		A().Shell:OpenView("stats")
		Mock.Advance(2)
		local f = A().Shell.views.stats.frame
		falsy(f.edit:IsShown()); falsy(f.new:IsShown())
		isNil(E():Open())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an officer writes a stat priority (BKT-12, BKT-13, BKT-14)", function()
	before_boot(setup(1))

	it("saves in order, drops the last relation, revises, removes and writes again", function()
		local rec = K():SavePrio("WARRIOR", "FURY", "raid", { note = " Buffs ", rows = rows({
			{ "HIT", ">", " up to  9% " }, { "STR", ">=" }, { "CRIT", "=" }, { "AGI", ">" }, { "STA", ">", "" } }) })
		truthy(rec)
		eq(rec.id, "P:WARRIOR:FURY:raid")
		deepEq(rec.s, { "HIT>:up to 9%", "STR>=", "CRIT=", "AGI>", "STA" }, "the last relation dropped, notes cleaned")
		local p = K():Prio("WARRIOR", "FURY", "raid")
		eq(#p.rows, 5); eq(p.rows[1].note, "up to 9%"); eq(p.rows[2].rel, ">="); eq(p.rows[5].rel, "")
		eq(K():PrioCount({ cls = "WARRIOR" }), 1)
		eq(K():GearCount(), 0, "a priority is not a gear set")
		local again = K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "STR" } }) }, rec.rev)
		eq(again.rev, 2)
		local removed = K():RemovePrio("WARRIOR", "FURY", "raid", again.rev)   -- the version that was read is given back
		eq(removed.del, true); isNil(removed.s); isNil(removed.note)
		isNil(K():Prio("WARRIOR", "FURY", "raid"))
		eq(select(2, K():RemovePrio("WARRIOR", "FURY", "raid")), "missing")
		eq(K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "AGI" } }) }, removed.rev).rev, 4)
	end)

	it("refuses bad fields before they leave", function()
		local function why(list, f)
			f = f or {}
			f.rows = rows(list)
			return select(2, K():SavePrio("WARRIOR", "FURY", "raid", f))
		end
		eq(why({}), "empty")
		eq(why({ { "MASTERY" } }), "stat", "an officer writes only the fixed keys")
		eq(why({ { "STR", ">" }, { "STR" } }), "twice")
		eq(why({ { "STR" }, { "AGI" } }), "relation")
		eq(why({ { "STR", "<" }, { "AGI" } }), "relation")
		eq(why({ { "STR", nil, ("x"):rep(21) } }), "statnote")
		eq(why({ { "STR" } }, { note = ("n"):rep(201) }), "note")
		eq(why({ { "STR" } }, { note = "1\n2\n3\n4\n5" }), "lines")
		local thirteen = {}
		for i = 1, 13 do thirteen[i] = { K().STATS[i], ">" } end
		eq(why(thirteen), "many")
		eq(select(2, K():SavePrio("WARRIOR", "FROST", "raid", { rows = rows({ { "STR" } }) })), "spec")
		eq(select(2, K():SavePrio("WARRIOR", "FURY", "dungeon", { rows = rows({ { "STR" } }) })), "context")
		truthy(K():SavePrio("WARRIOR", "ARMS", "pvp", { note = FULL_NOTE, rows = fullRows() }), "the fullest fits")
	end)

	it("does not replace a revision that changed while editing, unless the officer saves over it", function()
		local rec = K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "STR" } }) })
		truthy(accept(prio({ rev = rec.rev + 1, time = now() + 1 })))
		local none, why, author = K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "AGI" } }) }, rec.rev)
		isNil(none); eq(why, "changed"); eq(author, OFF)
		eq(K():SavePrio("WARRIOR", "FURY", "raid", { rows = rows({ { "AGI" } }) }, false).rev, rec.rev + 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the names of the stats (SPEC-24 §9.1, BKT-02)", function()
	before_boot(setup(3))

	it("come from the client's own strings, never a format string, else Accord's word, else the key", function()
		SPELL_STAT1_NAME = "Forza"
		ITEM_MOD_STRENGTH_SHORT = "Strength (item)"
		eq(K().StatName("STR"), "Forza", "the client's string, in its language")
		SPELL_STAT1_NAME = nil
		eq(K().StatName("STR"), "Strength (item)", "the next string the client has")
		ITEM_MOD_STRENGTH_SHORT = nil
		ARMOR = "%d Armor"
		eq(K().StatName("ARMOR"), W()["BK_STAT_ARMOR"], "a format string of the game is not a name")
		ARMOR = nil
		eq(K().StatName("AGI"), W()["BK_STAT_AGI"], "Accord's word when the client has none")
		eq(K().StatName("MASTERY"), "MASTERY", "a key of a newer client shows as it is")
		for _, key in ipairs(K().STATS) do truthy(K().STAT_GLOBALS[key], key .. " has its game strings") end
		for _, key in ipairs(K().STATS) do
			truthy(W()["BK_STAT_" .. key] ~= "BK_STAT_" .. key, key .. " has Accord's word")
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Stats page (SPEC-24 §9.2)", function()
	before_boot(setup(1))

	local function open()
		truthy(A().Shell:OpenView("stats"))
		Mock.Advance(2)
		return A().Shell.views.stats.frame
	end

	it("shows the stats in order, the equal ones on one band, the relations in symbol and words", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local f = open()
		truthy(f.empty:IsShown())
		eq(f.empty:GetText(), W()["BK_STATS_EMPTY"])
		truthy(f.new:IsShown())
		SPELL_STAT1_NAME = "Forza"
		truthy(accept(prio({ s = { "HIT>:up to 9%", "STR>=", "CRIT=", "AGI>", "MASTERY" } })))
		falsy(f.empty:IsShown())
		eq(f.title:GetText(), W()["BK_STATS_TITLE"])
		local bands = V().bands
		eq(#bands, 4)
		eq(bands[1].rel, ">"); eq(bands[2].rel, ">="); eq(#bands[3].rows, 2); eq(bands[3].rel, ">"); isNil(bands[4].rel)
		eq(V().shown, 5)
		local shown = {}
		for _, row in ipairs(f.rows) do
			if row:IsShown() then shown[#shown + 1] = { row.rank:GetText(), row.name:GetText(), row.note:GetText() } end
		end
		deepEq(shown[1], { "1", K().StatName("HIT"), "up to 9%" })
		deepEq(shown[2], { "2", "Forza", "" }, "the client's name")
		eq(shown[3][1], "3"); eq(shown[4][1], "3", "equal stats share their rank")
		eq(shown[5][2], "MASTERY")
		local rels = {}
		for _, r in ipairs(f.rels) do if r:IsShown() then rels[#rels + 1] = r.glyph:GetText() .. " " .. r.words:GetText() end end
		deepEq(rels, { "> " .. W()["BK_REL_GT"], ">= " .. W()["BK_REL_GE"], "> " .. W()["BK_REL_GT"] })
		local eqs = 0
		for _, r in ipairs(f.eqs) do if r:IsShown() then eqs = eqs + 1; eq(r.words:GetText(), W()["BK_REL_EQ"]) end end
		eq(eqs, 1)
		truthy(f.edit:IsShown()); falsy(f.new:IsShown())
		SPELL_STAT1_NAME = nil
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the officers' editor of a stat priority (SPEC-24 §9.2)", function()
	before_boot(setup(1))

	it("adds, moves, removes, sets relations and notes, and saves", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local d = E():Open()
		truthy(d)
		falsy(d.remove:IsShown())
		eq(select(2, E():Save()), "empty")
		truthy(E():Add("STR")); truthy(E():Add("HIT")); truthy(E():Add("CRIT")); truthy(E():Add("AGI"))
		falsy(E():Add("STR"), "not twice")
		falsy(E():Add("MASTERY"), "only the fixed keys")
		-- the menu offers the keys not used yet, by their names
		eq(#d.add.choices, #K().STATS - 4)
		falsy(d.rows[4].rel:IsShown(), "no relation on the last row")
		truthy(d.rows[3].rel:IsShown())
		falsy(d.rows[1].up:IsEnabled()); falsy(d.rows[4].down:IsEnabled())
		truthy(E():Move(2, -1))   -- HIT first
		truthy(E():SetRelation(2, "="))
		truthy(E():SetNote(1, "up to 9%"))
		eq(d.rows[1].note:GetText(), "up to 9%")
		truthy(E():Drop(4))
		-- the menu of the relation, typed by the officer as a click would
		d.rows[1].rel:Select(">=")
		local rec = E():Save()
		truthy(rec)
		deepEq(rec.s, { "HIT>=:up to 9%", "STR=", "CRIT" })
		falsy(d:IsShown())
		-- Edit: the rows come back; Cancel over a change asks once; Remove asks once
		d = E():Open()
		eq(#E().items, 3)
		eq(d.rows[1].note:GetText(), "up to 9%")
		truthy(d.remove:IsShown())
		truthy(E():Move(1, 1))
		falsy(E():Cancel())
		truthy(E():Cancel())
		E():Open()
		eq(select(2, E():Remove()), "confirm")
		truthy(E():Remove())
		isNil(K():Prio("WARRIOR", "FURY", "raid"))
		eq(#Mock.errors, 0)
	end)

	it("asks to save over a revision another officer wrote meanwhile", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local d = E():Open()
		E():Add("STR")
		truthy(accept(prio()))
		falsy(E():Save())
		eq(d.armed, "changed")
		eq(d.ok:GetLabel(), W()["BUILDS_SAVE_OVER"])
		eq(E():Save().rev, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Between clients: the criterion
local function kitOn(Mk) Mk.features = { community = true, buildkit = true } end
local function released(Mk) Mk.features = { community = true, buildkit = false } end   -- a v0.18 client: no kit

describe("a stat priority between clients", function()
	it("shows on another client in the same order with the same relations, named in that client's language", function()
		local function mixed(Mk, i) if i == 4 then released(Mk) else kitOn(Mk) end end
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 3 }, setup = mixed, latency = { 0.05, 0.3 }, seed = 71 }
		sim:advance(60)
		local off = sim:client(1):addon()
		truthy(off.BuildKit:SavePrio("WARRIOR", "FURY", "raid", { note = "Raid buffs.", rows = rows({
			{ "HIT", ">", "up to 9%" }, { "STR", ">=" }, { "CRIT", "=" }, { "AGI", ">" }, { "STA" } }) }))
		local id = "P:WARRIOR:FURY:raid"
		truthy(sim:advanceUntil(function() return sim:client(2):addon().Store:Get("buildkit", id) end, 60))
		-- the member who comes later speaks Italian: the game's own string names the stat
		sim:client(3):login()
		sim:client(3).E.SPELL_STAT1_NAME = "Forza"   -- a login is a new copy of the game
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Store:Get("buildkit", id) end, 25 * 60),
			"asked for and answered")
		local mine = off.BuildKit:Prio("WARRIOR", "FURY", "raid")
		local member = sim:client(3):addon()
		local theirs = member.BuildKit:Prio("WARRIOR", "FURY", "raid")
		deepEq(theirs.rows, mine.rows, "the same order, relations and notes")
		eq(theirs.rec.note, "Raid buffs.")
		eq(member.BuildKit.StatName("STR"), "Forza")
		member.BuildsShell:SetAll("WARRIOR", "raid", "FURY")
		local bands = member.StatsView.Bands()
		eq(bands[2].rows[1].name, "Forza")
		eq(bands[2].rel, ">=")
		eq(#bands[3].rows, 2)
		-- the v0.18 client: nothing of it, no refusal
		local old = sim:client(4):addon()
		eq(old.Store:Count("buildkit"), 0)
		for i = 1, 4 do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i) end
	end)
end)
