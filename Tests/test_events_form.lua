-- Creating, changing and cancelling guild events (M32.5; SPEC-30 §3.1, §3.3, §8, §9.4, §9.8; EVT-17 to EVT-19, EVT-52): the form of an official event and
-- of a member run with every field and limit, the reasons of the data module in words next to the field, nothing sent before Publish or Save, what
-- was typed kept when the data change or a save is refused; on the card edit, duplicate, move, close and open again, cancel with a reason, delete
-- without sign-ups, each with its question; the dialog of the ranks; Make the group; the keyboard; the narrow panel. With the switch off none of it is
-- there. The rules themselves are the data module's: test_events_data.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function C() return AzerothAccord.ScheduleCard end
local function F() return AzerothAccord.ScheduleForm end
local function FM() return AzerothAccord.ScheduleFormModel end
local function D() return AzerothAccord.ScheduleDialogs end
local function Shell() return A().Shell end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true, groups = true, groupfinder = false }
		M.pageMenu = "side"
		if opts.narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
		M.guild.Set{ name = "Accord", myRank = opts.rank or 3, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function realm() return A().Calendar.RealmNow() end
local function evening(days) return (math.floor(realm() / DAY) + days) * DAY + 20 * HOUR + 1800 end
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
-- An event of somebody else, so many days from now; returns its key.
local function come(kind, creator, days, more)
	count = count + 1
	local key = ("%s%d:%s:%d"):format(kind, math.floor(evening(days) / DAY), creator, count)
	accept(with({ id = "E:" .. key, author = creator, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(days) }, more))
	return key
end
-- Another version of an event, written by the officer.
local function redo(key, more)
	local e, copy = GE():Event(key), {}
	for k, v in pairs(e) do copy[k] = v end
	return accept(with(copy, with({ author = OFF, rev = e.rev + 1, time = GetServerTime() + 5 }, more)))
end
local function sign(char, key, ago, more)
	return accept(with({ id = "S:" .. char .. ":" .. key, author = char, a = "c", s = 1, r = "r", p = GetServerTime() - ago, t = GE():Event(key).s, time = GetServerTime() - math.min(ago, 5) }, more))
end

local function size(w, h)
	local f = V().frame
	f:SetWidth(w) f:SetHeight(h or 600)
	Mock.RunScript(f, "OnSizeChanged")
end
local function settle() Mock.Advance(2) end
local function open(w)
	truthy(V():Open())
	size(w or 1000)
	settle()
	return V().frame
end
local function said(fs) return fs:GetText() or "" end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function lacks(whole, part) falsy((whole or ""):find(part, 1, true), tostring(whole)) end
local function type_(box, text) box.edit:SetFocus() Mock.TypeInto(box.edit, text) end
local function fields(c) return c.fields end
local function frame() return F().frame end
local function records() local n = 0 for _, rec in pairs(S():Records(SET)) do if not rec.del then n = n + 1 end end return n end
-- The page with the form open, as a player writes: new, filled in, drawn.
local function begin(kind, w)
	open(w)
	truthy(F():Open({ mode = "new", kind = kind }))
	settle()
	return frame()
end
local function fill(f, title)
	type_(f.what.fields.title.ctl, title or "Molten Core, first half")
	settle()
end
local function bad(why, field) eq(F().Problem() and F().Problem().field, field, why) end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ rank = 1, features = { season = true, raid = true, schedule = false } })

	it("no form, no button, no dialog; the old page Events is as before", function()
		eq(select(2, F():Open({ mode = "new" })), "off") isNil(F().draft) isNil(F().frame)
		falsy(D():Ranks()) isNil(D().ranksDialog)
		falsy(FM().CanCreate()) falsy(FM().CanChooseRanks())
		isNil(select(1, GE():Create("o", {})))
		truthy(Shell():OpenView("events"))
		isNil(V().frame)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the button Create event and the form (SPEC-30 §3.1, §9.4)", function()
	before_boot(setup{ rank = 1 })

	it("Create event is at the end of the filters' row; an officer has the choice of the ranks before it", function()
		local f = open()
		truthy(f.create:IsShown()) truthy(f.ranks:IsShown())
		eq(f.create:GetLabel(), "Create event")
		local create, only = f.create, f.only
		truthy(select(2, create:GetPoint()) == f.main, "in the card of the table")
		local _, _, _, x1, y1 = only:GetPoint()
		local _, _, _, x2, y2 = create:GetPoint()
		truthy(x2 > x1 or y2 ~= y1, "after the other filters")
		f.create:Click()
		truthy(F().draft) truthy(frame():IsShown()) falsy(f.list:IsShown())
	end)

	it("a new official event begins as the form of the mockup: raid, the first instance, the places and the level of the instance", function()
		local f = begin("o")
		local d = F().draft
		eq(d.kind, "o") eq(d.category, "raid") eq(d.mode, "new")
		local first = FM().InstanceChoices("raid")[1].id
		local row = A().GroupActivities:Get(first)
		eq(d.inst, first) eq(d.places, row.size) eq(d.level, tostring(row.min))
		eq(said(f.title), "New official event")
		eq(said(f.what.head), "What") eq(said(f.when.head), "When") eq(said(f.who.head), "Who")
		truthy(f.what.fields.place.ctl:IsShown()) falsy(f.what.fields.placeText.ctl:IsShown(), "an instance: no text for the place")
		truthy(f.what.fields.kind.ctl:IsShown(), "an officer can make both: the type is chosen")
	end)

	it("the type is chosen when this player may make both; a member makes runs only", function()
		local f = begin("o")
		eq(#FM().Kinds(), 2)
		local kind = f.what.fields.kind
		truthy(kind.ctl:IsShown(), "a choice of the type") eq(kind.ctl:Selected(), "o")
		kind.ctl:Select("m")
		eq(F().draft.kind, "m") eq(said(frame().title), "New member run")
	end)

	it("a title, and Publish: one record, the card opens, it says that the event is published", function()
		local f = begin("o")
		fill(f, "Molten Core, first half")
		local before = records()
		truthy(f.publish:IsEnabled())
		f.publish:Click()
		eq(records(), before + 1)
		isNil(F().draft)
		local key = V().key
		truthy(key and key:find("^o"))
		local e = GE():Event(key)
		local row = A().GroupActivities:Get(FM().InstanceChoices("raid")[1].id)
		eq(e.n, "Molten Core, first half") eq(e.c, "raid") eq(e.i, row.mapID) eq(e.l, 180) eq(e.m, row.size) eq(e.v, row.min) isNil(e.x) isNil(e.f)
		truthy(C().frame:IsShown()) falsy(frame():IsShown())
		contains(said(C().frame.done), "Event published.")
		-- the day after tomorrow's evening, as the form proposed: 20:30 of the realm
		eq(e.s % DAY, 20 * HOUR + 1800)
	end)

	it("nothing is sent before Publish: typing, choosing and drawing write no record", function()
		local f = begin("o")
		local put, puts = S().Put, 0
		S().Put = function(...) puts = puts + 1 return put(...) end
		fill(f, "Draft")
		f.what.fields.category.ctl:Select("dungeon")
		f.when.fields.length.ctl:Select(90)
		f.who.full:Select("close")
		V():Changed() settle()
		S().Put = put
		eq(puts, 0) eq(#GE():Events(), 0)
	end)

	it("the handbook's pages: a menu of checks that stays open, three at most; they go into the record, and the card opens them", function()
		for i, slug in ipairs({ "raids", "loot", "rules", "extra" }) do
			truthy(S():Put("handbook", "P:" .. slug, { title = "Page " .. slug, body = "Text", order = i }))
		end
		local f = begin("o")
		fill(f, "With pages")
		eq(f.what.pages:GetLabel(), "None")
		F():PagesMenu(f.what.pages)
		local menu = A().Widgets.Menu.frame
		local items = {}
		for _, it in ipairs(menu.items) do if it.slug then items[#items + 1] = it end end
		eq(#items, 4)
		for i = 1, 4 do items[i].onClick() end
		deepEq(F().draft.pages, { "raids", "loot", "rules" }, "the fourth is not taken")
		eq(f.what.pages:GetLabel(), "3 chosen")
		items[2].onClick()
		deepEq(F().draft.pages, { "raids", "rules" })
		f.publish:Click()
		deepEq(GE():Event(V().key).o, { "raids", "rules" })
		eq(C().frame.info.links[1]:GetLabel(), "Page raids")
	end)

	it("every field of §3.1 goes into the record", function()
		local f = begin("o")
		fill(f, "Blackwing Lair")
		local d = F().draft
		f.what.fields.place.ctl:Select(469)
		f.what.fields.category.ctl:Select("raid")
		f.what.fields.place.ctl:Select(469)
		d.day = "2027-01-09" type_(f.when.fields.day.ctl, "") f.when.fields.day.ctl:SetText("2027-01-09") d.day = "2027-01-09"
		d.time = "21:00"
		f.when.fields.length.ctl:Select(150) f.when.fields.closing.ctl:Select(24)
		f.who.fields.places.ctl:Select(25) type_(f.who.fields.level.ctl, "") d.level = "58"
		f.who.fields.rank.ctl:Select(3)
		d.roles = { t = "3", h = "6", m = "8", r = "8" }
		f.who.full:Select("close")
		d.text = "Bring flasks.\nRead the handbook." d.pages = {}
		local f1 = FM().Parse(d)
		eq(f1.n, "Blackwing Lair") eq(f1.i, 469) eq(f1.l, 150) eq(f1.x, 24) eq(f1.m, 25) eq(f1.v, 58) eq(f1.k, 3) eq(f1.f, true)
		deepEq(f1.r, { t = 3, h = 6, m = 8, r = 8 }) eq(f1.d, "Bring flasks.\nRead the handbook.")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a member run (SPEC-30 §3.1, §9.4)", function()
	before_boot(setup{ rank = 3 })

	it("a member can make a run and nothing else: no type to choose, no choice of the ranks", function()
		local f = open()
		truthy(f.create:IsShown()) falsy(f.ranks:IsShown())
		deepEq(FM().Kinds(), { "m" })
		f.create:Click()
		eq(F().draft.kind, "m") eq(said(frame().title), "New member run")
		falsy(frame().what.fields.kind.ctl:IsShown())
		falsy(select(1, F():Open({ mode = "new", kind = "o" })) and F().draft.kind == "o", "never an official event")
	end)

	it("the places and the level come from the instance chosen; another place is a text", function()
		local f = begin("m")
		local what = f.what
		what.fields.category.ctl:Select("dungeon")
		local list = FM().InstanceChoices("dungeon")
		eq(list[#list].id, "text", "the last choice is another place")
		what.fields.place.ctl:Select(289)   -- Scholomance
		local d = F().draft
		eq(d.inst, 289) eq(d.places, 5) eq(d.level, "58")
		truthy(f.who.fields.places.ctl:Selected() == 5)
		falsy(what.fields.placeText.ctl:IsShown())
		what.fields.place.ctl:Select("text")
		truthy(what.fields.placeText.ctl:IsShown()) isNil(d.inst)
		type_(what.fields.placeText.ctl, "In front of the bank")
		fill(f, "Two quick runs")
		eq(FM().Parse(d).w, "In front of the bank")
		what.fields.category.ctl:Select("quest")
		isNil(F().draft.inst) truthy(what.fields.placeText.ctl:IsShown()) falsy(what.fields.place.ctl:IsShown())
	end)

	it("places and level that the player wrote stay when the instance changes", function()
		local f = begin("m")
		f.what.fields.category.ctl:Select("dungeon")
		f.who.fields.places.ctl:Select(8)
		f.who.fields.level.ctl.edit:SetFocus() Mock.TypeInto(f.who.fields.level.ctl.edit, "x") F().draft.level = "40"
		F().draft.mine.level = true
		f.what.fields.place.ctl:Select(289)
		eq(F().draft.places, 8) eq(F().draft.level, "40")
	end)

	it("Publish makes a member run of this player; the card has the actions of the organiser", function()
		local f = begin("m")
		f.what.fields.category.ctl:Select("dungeon")
		f.what.fields.place.ctl:Select(289)
		fill(f, "Scholomance tonight")
		f.publish:Click()
		local key = V().key
		truthy(key:find("^m")) truthy(key:find(ME, 1, true))
		local ids = {}
		for _, a in ipairs(FM().Actions(C().model)) do ids[#ids + 1] = a.id end
		eq(table.concat(ids, " "), "edit duplicate close group cancel delete")
	end)

	it("a member's limit of three runs is the data module's: the fourth is refused in words, and the draft stays", function()
		for i = 1, 3 do
			local f = begin("m")
			fill(f, "Run " .. i)
			f.publish:Click()
			truthy(V().key)
		end
		local f = begin("m")
		fill(f, "The fourth")
		f.publish:Click()
		truthy(F().draft, "the form stays open")
		eq(F().draft.title, "The fourth")
		contains(said(f.say), "You already have 3 runs to come")
		eq(f.what.fields.title.ctl:GetText(), "The fourth")
		eq(records(), 3)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the reasons of the data module, in words next to the field (§3.1)", function()
	before_boot(setup{ rank = 1 })

	local function say(f, name, card) return said((card or f.what).errs[name] or { GetText = function() return "" end }) end
	local function reason(card, name) local e = card.errs[name] return e and e:IsShown() and e:GetText() or "" end

	it("nothing is said before the first try; then the first field that is wrong, with the rule", function()
		local f = begin("o")
		eq(reason(f.what, "title"), "")
		f.publish:Click()
		truthy(F().draft)
		contains(reason(f.what, "title"), "title of 1 to 48 characters")
		eq(records(), 0)
		fill(f, "A title")
		eq(reason(f.what, "title"), "", "the reason goes away when it is mended")
	end)

	it("the start: a text that is no date, too soon (and the group finder), too far", function()
		local f = begin("o")
		fill(f, "Soon")
		local d = F().draft
		d.day, d.time = "tomorrow", "20:30"
		f.publish:Click()
		contains(reason(f.when, "start"), "YYYY-MM-DD") contains(reason(f.when, "start"), "30 minutes to 60 days")
		falsy(f.soon:IsShown())
		d.day, d.time = A().Dates.IsoStamp(realm() + 600):sub(1, 10), A().Dates.IsoStamp(realm() + 600):sub(12, 16)
		f.publish:Click()
		contains(reason(f.when, "start"), "too soon") truthy(f.soon:IsShown(), "the group finder is offered")
		eq(f.soon:GetLabel(), "Make the group")
		d.day, d.time = A().Dates.IsoStamp(realm() + 70 * DAY):sub(1, 10), "20:30"
		f.publish:Click()
		contains(reason(f.when, "start"), "30 minutes to 60 days") falsy(f.soon:IsShown())
		d.day, d.time = "2027-02-30", "20:30"
		f.publish:Click()
		contains(reason(f.when, "start"), "YYYY-MM-DD")
		eq(records(), 0)
	end)

	it("places, roles, level, description, pages: each says its limit", function()
		local f = begin("o")
		fill(f, "Limits")
		local d = F().draft
		local function try(field, card, text, mend)
			f.publish:Click()
			contains(reason(card, field), text)
			eq(records(), 0, field)
			mend()
			F():Touch()
			isNil(F().Problem(), field .. " mended")
		end
		d.level = "61"
		try("level", f.who, "level from 1 to 60", function() d.level = "60" end)
		d.places, d.roles = 10, { t = "6", h = "6" }
		try("roles", f.who, "at most the places", function() d.roles = { t = "2", h = "2" } end)
		d.roles = { t = "x" }
		try("roles", f.who, "Each role", function() d.roles = {} end)
		d.text = ("x"):rep(701)
		try("description", f.what, "At most 700 characters", function() d.text = "ok" end)
		d.pages = { "a", "b", "c", "d" }
		try("pages", f.what, "Up to three pages", function() d.pages = {} end)
		d.length = 20
		try("duration", f.when, "30 minutes to 8 hours", function() d.length = 120 end)
		d.where, d.inst, d.useText = "", nil, true
		try("where", f.what, "Choose an instance", function() d.where = "The bank" end)
		d.title = "A | title"
		try("title", f.what, "game codes", function() d.title = "Fine" end)
	end)

	it("a refusal that belongs to no field is said at the foot, and what was typed stays", function()
		local f = begin("o")
		fill(f, "Eleven")
		local top = GE().OFFICIAL_MAX
		GE().OFFICIAL_MAX = 2   -- the limit is the module's; two are enough to reach it
		for i = 1, 2 do come("o", OFF, 3 + i, { n = "Raid " .. i }) end
		f.publish:Click()
		GE().OFFICIAL_MAX = top
		truthy(F().draft)
		contains(said(f.say), "There are already 2 official events to come")
		eq(f.what.fields.title.ctl:GetText(), "Eleven")
		-- the guild's data change: the page is drawn again, and the words are still there
		come("o", OFF, 2, { n = "Another" })
		V():Changed() settle()
		eq(f.what.fields.title.ctl:GetText(), "Eleven") eq(F().draft.title, "Eleven")
		contains(said(f.say), "There are already")
		eq(records(), 3)
	end)

	it("what was typed stays when the guild's data change, and nothing is written", function()
		local f = begin("o")
		fill(f, "A long title that I am still writing")
		F().draft.text = "The description\nof two lines"
		f.what.box:SetText("The description\nof two lines")
		come("m", EVE, 2)
		V():Changed() settle() Mock.Advance(5)
		eq(f.what.fields.title.ctl:GetText(), "A long title that I am still writing")
		eq(F().draft.text, "The description\nof two lines")
		truthy(frame():IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- A published event of this officer, opened on its card.
local function mine(more)
	local f = begin("o")
	fill(f, "Blackwing Lair")
	for k, v in pairs(more or {}) do F().draft[k] = v end
	f.publish:Click()
	local key = V().key
	truthy(key)
	settle()
	return key
end
local function icon(id) return C().frame.act[id] end
local function press(id) icon(id):Click() settle() end
local function actions(m) local out = {} for _, a in ipairs(FM().Actions(m or C().model)) do out[#out + 1] = a.id end return table.concat(out, " ") end

describe("change an event: edit, move, duplicate (EVT-17, EVT-18)", function()
	before_boot(setup{ rank = 1 })

	it("the icons of the card are icons with a tooltip, in the order of use; an official event that is not over has all of them", function()
		local key = mine()
		eq(actions(), "edit duplicate template close cancel delete")
		for _, id in ipairs({ "edit", "duplicate", "close", "cancel", "delete" }) do
			truthy(icon(id):IsShown(), id)
			truthy(icon(id).action.label ~= "" and icon(id).action.tip ~= "", id)
		end
		falsy(icon("open"):IsShown()) falsy(icon("group"):IsShown(), "no group for an official event")
		eq(icon("edit").action.label, "Edit event") eq(icon("cancel").action.label, "Cancel event")
		-- one icon for each name (docs/specs/ui-icons.md), never a long button
		eq(A().Assets.ActionIcon("EVT_DUPLICATE"), "copy") eq(A().Assets.ActionIcon("EVT_CLOSE_SIGNUPS"), "lock") eq(A().Assets.ActionIcon("EVT_DELETE"), "trash")
		truthy(icon("edit"):GetWidth() <= 40)
	end)

	it("Edit opens the form with the event; Save writes it again and the card shows the change", function()
		local key = mine()
		press("edit")
		local f = frame()
		truthy(F().draft) eq(F().draft.mode, "edit") eq(said(f.title), "Edit event")
		eq(f.what.fields.title.ctl:GetText(), "Blackwing Lair") eq(f.when.fields.time.ctl:GetText(), "20:30")
		eq(f.publish:GetLabel(), "Save")
		local before = GE():Event(key).rev
		f.what.fields.title.ctl:SetText("") type_(f.what.fields.title.ctl, "Blackwing Lair, second night")
		f.publish:Click()
		isNil(F().draft)
		eq(V().key, key) eq(GE():Event(key).n, "Blackwing Lair, second night") truthy(GE():Event(key).rev > before)
		contains(said(C().frame.done), "Event saved.")
		contains(said(C().frame.info.title), "second night")
	end)

	it("a new day or start moves the event; the players who signed up are asked if it is still good (EVT-18)", function()
		local key = mine()
		sign(BOB, key, 60, { r = "t" })
		press("edit")
		local f, d = frame(), F().draft
		contains(said(f.when.hint), "moves the event")
		local e = GE():Event(key)
		d.time = "21:30"
		f.publish:Click()
		isNil(F().draft)
		eq(GE():Event(key).s, e.s + HOUR)
		local m = C().Model(key)
		local bob = m.st.rows[BOB]
		truthy(bob.moved, "Bob answered for the old time")
	end)

	it("EVT-17: not more than 3 days after the first day, and the reason says what to do", function()
		local key = mine()
		press("edit")
		local f, d = frame(), F().draft
		local day = math.floor(GE():Event(key).s / DAY)
		d.day = A().Dates.IsoStamp((day + 4) * DAY):sub(1, 10)
		f.publish:Click()
		truthy(F().draft)
		contains(said(f.when.errs.start), "at most 3 days after its first day") contains(said(f.when.errs.start), "duplicate it")
		d.day = A().Dates.IsoStamp((day + 3) * DAY):sub(1, 10) F():Touch()
		isNil(F().Problem())
		f.publish:Click()
		isNil(F().draft)
		eq(math.floor(GE():Event(key).s / DAY), day + 3)
	end)

	it("somebody else changed it while this was written: look again, then save", function()
		local key = mine()
		press("edit")
		local f = frame()
		type_(f.what.fields.title.ctl, "!")
		redo(key)
		f.publish:Click()
		truthy(F().draft)
		contains(said(f.say), "Somebody changed this event while you wrote")
		f.publish:Click()
		isNil(F().draft)
		truthy(GE():Event(key).n:find("!", 1, true))
	end)

	it("Duplicate: a new event a week later with the same content; nobody is signed up; the old one stays", function()
		local key = mine({ text = "Bring flasks.", closing = 2 })
		sign(BOB, key, 60)
		press("duplicate")
		local f, d = frame(), F().draft
		eq(d.mode, "duplicate") eq(said(f.title), "New event from a copy")
		local e = GE():Event(key)
		eq(d.day, A().Dates.IsoStamp(e.s + 7 * DAY):sub(1, 10)) eq(d.time, "20:30") eq(d.title, "Blackwing Lair") eq(d.closing, 2) eq(d.text, "Bring flasks.")
		f.publish:Click()
		local copy = V().key
		ne(copy, key)
		eq(GE():Event(copy).s, e.s + 7 * DAY) eq(GE():Event(copy).x, 2) eq(GE():Event(copy).d, "Bring flasks.")
		eq(next(GE():SignUps(copy)), nil) truthy(GE():Event(key)) eq(records(), 3)
	end)

	it("an event made elsewhere with a length, a closing or an instance that the menus do not offer still shows them", function()
		local key = come("o", OFF, 2, { l = 45, x = 5, i = 99999 })
		truthy(V():Open(key)) size(1000) settle()
		press("edit")
		local f = frame()
		eq(f.when.fields.length.ctl:Selected(), 45) eq(f.when.fields.closing.ctl:Selected(), 5)
		eq(f.what.fields.place.ctl:Selected(), 99999)
		eq(FM().DurationText(45), "45 min") eq(FM().DurationText(90), "1 h 30 min") eq(FM().ClosingText(5), "5 h before")
		f.publish:Click()
		isNil(F().draft)
		eq(GE():Event(key).l, 45) eq(GE():Event(key).x, 5) eq(GE():Event(key).i, 99999)
	end)

	it("a past event can be duplicated, not changed; a cancelled one too", function()
		local key = come("o", OFF, -2, { n = "Last week", time = GetServerTime() - 4 * DAY })
		truthy(V():Open(key)) size(1000) settle()
		eq(actions(), "duplicate template delete")
	end)
end)

describe("a member and the actions of the card (SPEC-30 §3.1, §8)", function()
	before_boot(setup{ rank = 3 })

	it("a member has none on an official event or on somebody else's run", function()
		local o, m = come("o", OFF, 2), come("m", EVE, 2, { n = "Eve's run" })
		open()
		truthy(V():Open(o)) settle()
		eq(actions(), "") falsy(C().frame.strip:IsShown())
		truthy(V():Open(m)) settle()
		eq(actions(), "")
		isNil(select(2, GE():Cancel(m, "x")) and nil, "the data module refuses too")
		eq(select(2, GE():Cancel(m, "x")), "authority")
	end)

	it("an officer who cancels a member's run cannot delete it: the icon says why", function()
		local m = come("m", EVE, 2, { n = "Eve's run" })
		A().Role.IsOfficer = function() return true end
		open()
		truthy(V():Open(m)) settle()
		eq(actions(), "edit duplicate close group cancel delete")
		local del = icon("delete")
		falsy(del:IsEnabled()) contains(del.action.why, "Only the organiser")
	end)
end)

describe("close and open the sign-ups, cancel with a reason, delete (EVT-19)", function()
	before_boot(setup{ rank = 1 })

	it("Close sign-ups closes them by hand; Open again gives them back; neither asks (it can be taken back)", function()
		local key = mine()
		press("close")
		eq(GE():Event(key).st, "c") eq(C().model.state, "closed")
		contains(said(C().frame.done), "Sign-ups closed.")
		eq(actions(), "edit duplicate template open cancel delete")
		press("open")
		isNil(GE():Event(key).st) eq(C().model.state, "open")
		contains(said(C().frame.done), "open again")
		isNil(D().ask)
	end)

	it("Cancel asks first, with the reason: the first press writes nothing, Keep it closes the question", function()
		local key = mine()
		local before = GE():Event(key).rev
		press("cancel")
		truthy(D().ask) eq(D().askDialog.title:GetText(), "Cancel this event?")
		contains(D().askDialog.text:GetText(), "cannot be undone")
		eq(GE():Event(key).rev, before) isNil(GE():Event(key).st)
		D().askDialog.keep:Click()
		isNil(D().ask) falsy(D().askDialog:IsShown())
		eq(GE():Event(key).rev, before)
	end)

	it("Cancel event with a reason: everybody who signed up reads it; the card says so", function()
		local key = mine()
		sign(BOB, key, 60)
		press("cancel")
		type_(D().askDialog.field, "Too few tanks")
		D().askDialog.confirm:Click()
		isNil(D().ask)
		eq(GE():Event(key).st, "x") eq(GE():Event(key).y, "Too few tanks")
		eq(C().model.state, "cancelled")
		contains(said(C().frame.done), "Event cancelled.")
		eq(actions(), "duplicate template delete")
		falsy(icon("delete"):IsEnabled(), "somebody had signed up")
		contains(icon("delete").action.why, "cancel it instead")
	end)

	it("a reason that is too long is refused in the question, and the question stays open", function()
		local key = mine()
		press("cancel")
		D().ask.value = ("x"):rep(101)
		D():Confirm()
		truthy(D().ask) contains(said(D().askDialog.say), "too long") isNil(GE():Event(key).st)
		D().ask.value = "ok" D():Confirm()
		isNil(D().ask) eq(GE():Event(key).st, "x")
	end)

	it("Enter in the field of the question confirms it; Esc keeps the event", function()
		local key = mine()
		press("cancel")
		type_(D().askDialog.field, "No raid tonight")
		Mock.RunScript(D().askDialog.field.edit, "OnEnterPressed")
		eq(GE():Event(key).st, "x") eq(GE():Event(key).y, "No raid tonight")
		local key2 = mine()
		press("cancel")
		truthy(D().askDialog:IsShown())
		D().askDialog:Hide()
		isNil(D().ask) isNil(GE():Event(key2).st)
	end)

	it("Delete asks first and only an event without sign-ups goes; the page is the list again, and says so", function()
		local key = mine()
		press("delete")
		truthy(D().ask) eq(D().askDialog.title:GetText(), "Delete this event?")
		truthy(GE():Event(key), "not yet")
		D().askDialog.confirm:Click()
		isNil(GE():Event(key)) isNil(V().key)
		contains(said(V().frame.foot), "Event deleted.")
		truthy(V().frame.list:IsShown())
	end)

	it("Delete is off with sign-ups, and the data module refuses it too (EVT-19)", function()
		local key = mine()
		sign(EVE, key, 30)
		V():Changed() settle()
		falsy(icon("delete"):IsEnabled())
		eq(select(2, GE():Delete(key)), "signed")
		truthy(GE():Event(key))
	end)

	it("the card of an event that somebody else cancelled has no icon of change", function()
		local key = mine()
		redo(key, { st = "x" })
		settle()
		eq(actions(), "duplicate template delete")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the dialog of the ranks (EVT-52, Q297)", function()
	before_boot(setup{ rank = 1 })

	local function chip(i) return D().ranksDialog.chips[i] end

	it("an officer opens it from the icon; the officers' ranks are named and not chosen; Save writes one record", function()
		local f = open()
		eq(A().Assets.ActionIcon("EVT_RANKS"), "users")
		f.ranks:Click()
		truthy(D().ranks) truthy(D().ranksDialog:IsShown()) eq(D().ranksDialog.title:GetText(), "Who creates events")
		contains(D().ranksDialog.officers:GetText(), "Officer")
		falsy(chip(1) and chip(1):IsShown(), "an officers' rank is not a choice") truthy(chip(2):IsShown()) truthy(chip(3):IsShown())
		local puts = 0
		local put = S().Put
		S().Put = function(...) puts = puts + 1 return put(...) end
		chip(2):Click()
		D().ranksDialog.from:Select(2)
		eq(puts, 0, "nothing is written before Save")
		D().ranksDialog.save:Click()
		S().Put = put
		eq(puts, 1)
		isNil(D().ranks)
		local c = GE().Config()
		deepEq(c.ranks, { { i = 2, n = "Raid lead" } }) deepEq(c.from, { i = 2, n = "Raid lead" })
		contains(said(V().frame.foot), "Saved.")
	end)

	it("a chosen rank may make official events; the others may not (EVT-52)", function()
		open()
		truthy(GE():SetRanks({ 2 }, nil))
		truthy(GE().IsWriter({ rankIndex = 2 })) falsy(GE().IsWriter({ rankIndex = 3 })) truthy(GE().IsWriter({ rankIndex = 1, officer = true }))
		D():Ranks()
		truthy(chip(2):IsSelected() or D().ranks.official[2])
		falsy(D().ranks.official[3])
	end)

	it("a rank that was renamed stops counting until it is chosen again, and the dialog says so", function()
		open()
		truthy(S():Put("guildcfg", "events", { ranks = { { i = 2, n = "Old name" } } }))
		falsy(GE().IsWriter({ rankIndex = 2 }), "renamed: no right until it is confirmed")
		D():Ranks()
		falsy(D().ranks.official[2]) deepEq(D().ranks.stale, { "Old name" })
		contains(D().ranksDialog.say:GetText(), "Renamed: Old name")
		chip(2):Click()
		D().ranksDialog.save:Click()
		truthy(GE().IsWriter({ rankIndex = 2 }))
		deepEq(GE().Config().ranks, { { i = 2, n = "Raid lead" } })
	end)

	it("Close leaves the choice as it was", function()
		D():Ranks()
		chip(3):Click()
		D().ranksDialog.close:Click()
		isNil(D().ranks) isNil(GE().Config())
	end)
end)

describe("a member and the ranks (EVT-52, Q297)", function()
	before_boot(setup{ rank = 3 })

	it("no icon and no dialog for a member; from a rank the member may not make a run", function()
		local f = open()
		falsy(f.ranks:IsShown()) falsy(D():Ranks()) isNil(D().ranksDialog)
		truthy(f.create:IsShown())
		truthy(S():Accept("guildcfg", { id = "events", author = OFF, rev = 1, time = GetServerTime(), ranks = {}, from = { i = 2, n = "Raid lead" } }, { sender = "Officer" }))
		V():Changed() settle()
		falsy(GE().CanRun()) falsy(FM().CanCreate()) falsy(V().frame.create:IsShown())
		eq(select(2, F():Open({ mode = "new" })), "authority")
		isNil(F().draft)
	end)
end)

describe("Make the group (SPEC-30 §9.8)", function()
	before_boot(setup{ rank = 3 })

	it("at the start of a member run it opens the form of the group finder with the instance and the level, and publishes nothing", function()
		local f = begin("m")
		f.what.fields.category.ctl:Select("dungeon")
		f.what.fields.place.ctl:Select(289)
		fill(f, "Scholomance tonight")
		f.publish:Click()
		local key = V().key
		truthy(icon("group"):IsShown()) truthy(icon("group"):IsEnabled())
		eq(icon("group").action.label, "Make the group")
		press("group")
		local G = A().GroupsView
		local form = G.frame.holders.form
		truthy(form:IsShown(), "the form of the group finder is the page now")
		eq(form.kind:Selected(), "dungeon") eq(form.instance:Selected(), 289) eq(form.boxes.min:GetText(), "58")
		isNil(A().GroupsModel.OwnListing(), "nothing was published")
		eq(GE():Event(key).n, "Scholomance tonight")
	end)

	it("a place that is a text goes in as a text, and a quest is a quest", function()
		eq(select(1, FM().Group({ c = "pvp", w = "Warsong Gulch" })), "pvp")
		local kind, act, levels = FM().Group({ c = "raid", i = 409, v = 60 })
		eq(kind, "raid") eq(act, 409) eq(levels.min, 60)
		truthy(A().GroupsView:Compose("quest", "Hogger", { min = 5, max = 10 }))
		local form = A().GroupsView.frame.holders.form
		eq(form.actText:GetText(), "Hogger") eq(form.kind:Selected(), "quest")
	end)
end)

describe("the keyboard (docs/specs/ui-style.md §9.19)", function()
	before_boot(setup{ rank = 1 })

	local function tab(edit, shift)
		Mock.world.shift = shift == true
		Mock.RunScript(edit, "OnTabPressed")
		Mock.world.shift = false
	end

	it("Tab goes through the boxes in the order of the page and round again; Shift goes back", function()
		local f = begin("o")
		local order = { f.what.fields.title.ctl.edit, f.what.box, f.when.fields.day.ctl.edit, f.when.fields.time.ctl.edit, f.who.fields.level.ctl.edit }
		for _, fld in ipairs(f.who.roles) do order[#order + 1] = fld.ctl.edit end
		order[1]:SetFocus()
		for i = 2, #order do
			tab(order[i - 1])
			truthy(order[i]:HasFocus(), "box " .. i)
		end
		tab(order[#order])
		truthy(order[1]:HasFocus(), "round again")
		tab(order[1], true)
		truthy(order[#order]:HasFocus(), "Shift: backwards")
		eq(#Mock.errors, 0)
	end)

	it("Enter in a box of one line publishes; in the description it is a new line and publishes nothing", function()
		local f = begin("o")
		type_(f.what.fields.title.ctl, "By the keyboard")
		f.what.box:SetFocus()
		Mock.RunScript(f.what.box, "OnEnterPressed")
		eq(records(), 0)
		Mock.RunScript(f.when.fields.time.ctl.edit, "OnEnterPressed")
		eq(records(), 1) truthy(V().key)
	end)

	it("Enter with something wrong says what, at the field, and writes nothing", function()
		local f = begin("o")
		Mock.RunScript(f.what.fields.title.ctl.edit, "OnEnterPressed")
		eq(records(), 0) truthy(F().draft)
		contains(said(f.what.errs.title), "title of 1 to 48")
	end)

	it("Back asks first when something was written, and not when nothing was", function()
		local f = begin("o")
		f.back:Click()
		isNil(F().draft) truthy(V().frame.list:IsShown())
		f = begin("o")
		fill(f, "Half a title")
		f.back:Click()
		truthy(F().draft) truthy(D().ask) eq(D().askDialog.title:GetText(), "Leave without publishing?")
		D().askDialog.keep:Click()
		truthy(F().draft) eq(f.what.fields.title.ctl:GetText(), "Half a title")
		f.cancel:Click()
		settle()
		D().askDialog.confirm:Click()
		isNil(F().draft) falsy(frame():IsShown()) truthy(V().frame.list:IsShown())
		eq(records(), 0)
	end)

	it("Leave goes back to the card of the event that was being changed", function()
		local key = mine()
		press("edit")
		type_(frame().what.fields.title.ctl, "x")
		frame().back:Click()
		settle()
		D().askDialog.confirm:Click()
		eq(V().key, key) truthy(C().frame:IsShown())
	end)
end)

describe("the texts of the reserve (the owner, 2026-12-21)", function()
	before_boot(setup{ rank = 3 })
	it("the organiser decides who comes from the reserve, and the word says it", function()
		eq(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)["EVT_RESERVE_TIP"], "Only if needed: the organiser chooses.")
		local key = come("o", OFF, 2)
		open() truthy(V():Open(key)) settle()
		local tip = {}
		for _, b in ipairs(C().frame.form.answers) do if b.answer == "r" then tip = b end end
		truthy(tip.answer == "r")
	end)
end)

describe("the narrow panel of the guild window", function()
	before_boot(setup{ rank = 1, narrow = true })

	it("the cards stand one under the other, inside the panel; the button and the form work", function()
		local f = open(420)
		eq(V().Narrow(420), true)
		truthy(f.create:IsShown())
		f.create:Click()
		settle()
		local form = frame()
		local page = form.body.page
		truthy(form.what:GetWidth() <= 420 and form.when:GetWidth() <= 420 and form.who:GetWidth() <= 420)
		local _, _, _, _, y1 = form.what:GetPoint()
		local _, _, _, _, y2 = form.when:GetPoint()
		local _, _, _, x3, y3 = form.who:GetPoint()
		truthy(y2 < y1 and y3 < y2 and x3 == 0, "one under the other")
		truthy(form.publish:IsShown() and form.cancel:IsShown())
		fill(form, "Narrow")
		form.publish:Click()
		truthy(V().key) eq(#Mock.errors, 0)
	end)

	it("the card with its icons stands in the panel too", function()
		local f = open(420)
		f.create:Click()
		fill(frame(), "Card in the panel")
		frame().publish:Click()
		settle()
		truthy(C().frame.strip:IsShown())
		local last = icon("delete")
		truthy(last:IsShown())
		eq(#Mock.errors, 0)
	end)
end)
