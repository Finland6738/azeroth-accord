-- The officers' editor of the public profile (M20.3; SPEC-25 §3-§5, §9.2, §11, §13; SPEC-10 Q141-Q162): the model ported
-- from Guild Finder's editor (checklist, typed text, languages, activities, days and times, the "Looking for" grid,
-- requirements, Discord, the part switches), the live preview built from the same answer an outsider receives (the done
-- criterion of M20.3: field by field), the draft on this computer, Publish / Save changes in one revision, Take back, the
-- emblem from the tabard or designed, the page in the Officers destination, the demo and the switch `discovery`.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function GP() return AzerothAccord.GuildProfile end
local function M() return AzerothAccord.ProfileEditorModel end
local function Ed() return AzerothAccord.ProfileEditor end
local function EM() return AzerothAccord.Emblems end
local function E() return AzerothAccord.ProfileEnums end

local BOB, ANN, OFF = "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000C0C"

local function setup(rank, features, extra)
	return function(Mk)
		Mk.features = features or { discovery = true }
		local members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Ann", level = 60, class = "PRIEST", rank = 3, guid = ANN, online = true },
			{ name = "Boss", level = 60, class = "WARRIOR", rank = 1, guid = OFF, online = true },
			{ name = "Cat", level = 42, class = "DRUID", rank = 4, guid = "Player-1-00000C01", online = true },
			{ name = "Dan", level = 60, class = "HUNTER", rank = 4, guid = "Player-1-00000C02", online = true },
			{ name = "Eve", level = 25, class = "ROGUE", rank = 4, guid = "Player-1-00000C03", online = true },
		}
		local g = { name = "Accord", myRank = rank, members = members }
		for k, v in pairs(extra or {}) do g[k] = v end
		Mk.guild.Set(g)
	end
end

-- A complete draft, as an officer fills the pages.
local function draft(extra)
	local f = { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, note = "Be kind", disc = "https://discord.gg/accord-guild", pub = GP().DEFAULT_PUB }
	for k, v in pairs(extra or {}) do if v == false then f[k] = nil else f[k] = v end end
	return f
end

-- What a player outside the guild receives: the answer through the wire (CBOR, as every message of Accord) and the
-- receiver's validation of SPEC-25 §3.3.
local function received(answer)
	local C = A().Compat
	local bytes = assert(C.CBOR.Encode(answer))
	local out = assert(C.CBOR.Decode(bytes))
	out.p = GP().Sanitize(out.p)
	return out
end

local function keysOf(t)
	local out = {}
	for k in pairs(t or {}) do out[#out + 1] = tostring(k) end
	table.sort(out)
	return out
end

local function texts(lines)
	local out = {}
	for i, l in ipairs(lines) do out[i] = l.id .. "=" .. l.text end
	return out
end

local function openPage()
	truthy(A().Shell:OpenView("officers"))
	truthy(A().OfficersView:ShowPage("profile"))
	return Ed().frame
end

describe("the editor's model: the checklist and the main button (SPEC-25 §4)", function()
	before_boot(setup(1))

	it("lists what is missing, page by page, as GuildProfile.Missing does", function()
		local view = M().View({})
		falsy(view.complete)
		eq(view.first.id, "sub"); eq(view.first.step, "identity")
		local states = {}
		for _, it in ipairs(view.items) do states[it.id] = it.state end
		deepEq(states, { sub = "todo", emblem = "optional", desc = "todo", lang = "todo", pace = "todo", tags = "todo",
			looking = "todo", discord = "optional" })
		eq(view.steps[1].count, 1); eq(view.steps[2].count, 2); eq(view.steps[6].status, "optional")
		eq(#GP().Missing({}), 6)
		local full = M().View(draft())
		truthy(full.complete); eq(full.ready, 7); eq(full.problems, 0)
		deepEq(GP().Missing(M().Clean(draft())), {})
		eq(M().ReadyText(full.ready), "7 of 7 pages ready")
		eq(#Mock.errors, 0)
	end)

	it("tells a short description, a bad Discord and recruitment closed apart", function()
		local v = M().View(draft({ desc = "Too short" }))
		falsy(v.complete); eq(v.first.id, "desc"); eq(v.first.state, "bad")
		eq(v.first.hint, "9 characters: at least 30 are needed.")
		v = M().View(draft({ disc = "http://example.com/join" }))
		falsy(v.complete); eq(v.first.id, "discord")
		v = M().View(draft({ rec = 0, want = false }))
		truthy(v.complete, "closed recruitment needs no classes")
		v = M().View(draft({ rec = false, want = false }))
		eq(v.first.id, "looking")
		eq(#Mock.errors, 0)
	end)

	it("offers Publish, then Save changes only after a change, and says why not", function()
		local view = M().View(draft())
		local a = M().Action(view, { canWrite = true })
		eq(a.mode, "publish"); truthy(a.enabled); eq(a.label, "Publish")
		a = M().Action(view, { canWrite = true, published = true, changed = false })
		eq(a.mode, "save"); falsy(a.enabled); eq(a.kind, "unchanged")
		a = M().Action(view, { canWrite = true, published = true, changed = true })
		truthy(a.enabled); eq(a.label, "Save changes")
		a = M().Action(M().View({}), { canWrite = true })
		falsy(a.enabled); eq(a.kind, "incomplete"); eq(a.step, "identity"); eq(a.reason, "Something is missing in Identity.")
		a = M().Action(view, { canWrite = false, why = "authority" })
		eq(a.kind, "role"); eq(a.reason, "Only the Guild Master and the officers write the public profile.")
		a = M().Action(view, { canWrite = true, conflict = "Bob" })
		eq(a.label, "Save over theirs")
		eq(#Mock.errors, 0)
	end)
end)

describe("the editor's model: the fields (ported from Guild Finder)", function()
	before_boot(setup(1))

	it("cuts typed text to the limits as it is typed, counting a | twice", function()
		local sub, cut = M().Clamp(string.rep("a", 70), M().SubMax())
		eq(#sub, 60); truthy(cut)
		eq(M().Clamp("a|b", 4), "a|b", "a pipe counts as two: 4 characters")
		eq(M().Clamp("a|bc", 4), "a|b")
		local lines = {}
		for i = 1, 14 do lines[i] = "line " .. i end
		local desc = M().Clamp(table.concat(lines, "\n"), M().DescMax(), M().DescLines())
		local _, breaks = desc:gsub("\n", "")
		eq(breaks, 11, "12 lines")
		eq(M().Clamp("two\nlines", 60), "twolines", "a one-line field loses its line breaks")
		local st = M().TextStats("Hello", 60)
		eq(st.text, "5/60"); falsy(st.over)
		eq(M().TextStats("ab\ncd", 500, 12).text, "5/500 characters · 2/12 lines", "a line break counts, as in Guild Finder")
		eq(#Mock.errors, 0)
	end)

	it("ticks any number of languages, no main one, lang1 the lowest for older clients (#395, #406)", function()
		local f = M().Patch({}, M().ToggleLanguage({}, 5))
		eq(f.lang, 16); eq(f.lang1, 5)
		f = M().Patch(f, M().ToggleLanguage(f, 1))
		eq(f.lang, 17); eq(f.lang1, 1, "lang1 follows the lowest ticked language")
		f = M().Patch(f, M().ToggleLanguage(f, 1))
		eq(f.lang, 16); eq(f.lang1, 5, "unticking the lowest moves lang1, never adds it back")
		f = M().Patch(f, M().ToggleLanguage(f, 21))   -- Filipino, a language of #406
		eq(f.lang, 16 + 2 ^ 20); eq(M().Clean(f).lang, 16 + 2 ^ 20, "the new languages pass Sanitize")
		f = M().Patch(f, M().ToggleLanguage(f, 5))
		f = M().Patch(f, M().ToggleLanguage(f, 21))
		isNil(f.lang); isNil(f.lang1)
		eq(M().Items(f)[4].state, "todo", "no language left: the checklist asks for one")
		isNil(M().ToggleLanguage({}, 30), "no language 30")
		-- the order: the game's language first, then by name, Other last
		local list = M().Languages({ lang = 16 }, "itIT")
		eq(#list, 29); eq(list[1].id, 5); truthy(list[1].on); eq(list[#list].id, 9)
		eq(E().LANGUAGE_COUNT, 29)
		eq(E().LanguageOrder("enUS")[1], 1)
		eq(#Mock.errors, 0)
	end)

	it("picks 1 to 3 activities in order and never offers Housing (Q157)", function()
		local list, what = M().ToggleTag({}, 2)
		deepEq(list, { 2 }); eq(what, "added")
		list = M().ToggleTag(M().ToggleTag(list, 1), 11)
		deepEq(list, { 2, 1, 11 })
		local same, full = M().ToggleTag(list, 5)
		eq(full, "full"); deepEq(same, { 2, 1, 11 })
		list = M().ToggleTag(list, 2)
		deepEq(list, { 1, 11 }, "taking one out renumbers the rest")
		local offered = M().Offered({})
		eq(#offered, 12)
		for _, id in ipairs(offered) do truthy(id ~= 13) end
		local withHousing = M().Offered({ tags = { 13 } })
		eq(withHousing[#withHousing], 13, "a profile that carries it can take it out")
		eq(#Mock.errors, 0)
	end)

	it("stores days and times in UTC and shows them in the officer's time", function()
		-- 20:00-22:00 on Monday in UTC+1 is 19:00-21:00 on Monday UTC
		local patch = M().SchedulePatch({ days = 1, from = 1200, to = 1320 }, 60)
		eq(patch.days, 1); eq(patch.t0, 1140); eq(patch.t1, 1260)
		local s = M().Schedule(M().Patch({}, patch), 60)
		eq(s.days, 1); eq(s.from, 1200); eq(s.to, 1320)
		-- 01:00-03:00 on Tuesday in UTC+2 starts on Monday 23:00 UTC
		patch = M().SchedulePatch({ days = 2, from = 60, to = 180 }, 120)
		eq(patch.days, 1); eq(patch.t0, 1380); eq(patch.t1, 60)
		eq(M().Schedule(M().Patch({}, patch), 120).days, 2)
		patch = M().SchedulePatch({ days = 3, allDay = true }, 60)
		eq(patch.t0, 0); eq(patch.t1, 0)
		patch = M().SchedulePatch({ days = 3, from = 600 }, 60)
		eq(patch.t0, false, "half a window stores no time")
		eq(M().DaysText(1 + 2 + 4 + 8 + 16), "Mon–Fri"); eq(M().DaysText(4 + 32 + 64), "Wed, Sat, Sun")
		eq(M().DaysText(127), "Every day"); eq(M().OffsetText(-330), "UTC-5:30"); eq(M().OffsetText(120), "UTC+2")
		eq(M().ToggleDay(5, 1), 4); eq(M().ToggleDay(4, 1), 5)
		eq(#Mock.errors, 0)
	end)

	it("builds `want` from the grid, for the classes of the faction", function()
		eq(M().Faction(), "Horde")
		local classes = M().GridClasses("Horde")
		eq(classes[1].id, 0, "Any class first")
		for _, c in ipairs(classes) do truthy(c.id ~= 2, "no Paladin for the Horde") end
		local want, what = M().ToggleRole({}, 8, 1, "Horde")
		eq(what, "blocked", "a mage cannot tank"); deepEq(want, {})
		want = M().ToggleRole(want, 8, 12, "Horde")
		deepEq(want, { [8] = 8 }, "the DPS column gives a mage the ranged bit only")
		want = M().ToggleRole(want, 7, 12, "Horde")
		eq(want[7], 12, "a shaman: melee and ranged")
		want = M().ToggleRole(want, 7, 12, "Horde")
		isNil(want[7], "DPS off takes both bits")
		want = M().ToggleClass(want, 11, "Horde")
		eq(want[11], 15)
		local patch = M().WantPatch({}, want, "Horde")
		eq(patch.rec, 2, "some classes: the yellow badge")
		local closed = M().StatusPatch(M().Patch({}, patch), 0, "Horde")
		eq(closed.want, false); eq(closed.rec, 0)
		local open = M().StatusPatch({}, 1, "Horde")
		deepEq(open.want, { [0] = 15 }); eq(open.rec, 1, "Recruiting with an empty grid: any class, the green badge")
		eq(M().StatusPatch(M().Patch({}, patch), 1, "Horde").rec, 2, "Recruiting keeps the state the grid says")
		eq(M().Derived({ [0] = 15 }, "Horde"), 1)
		local all = {}
		for _, id in ipairs(E().ClassesForFaction("Horde")) do all[id] = E().ValidRoles(id) end
		eq(M().Derived(all, "Horde"), 1, "every class with every role is open")
		eq(M().Badge(1).tone, "ok"); eq(M().Badge(2).tone, "warn"); eq(M().Badge(0).tone, "err")
		eq(M().Badge(2).icon, "filter_alt"); isNil(M().Badge(nil))
		deepEq(M().STATUS_ORDER, { 1, 0 }, "two choices only (#395)")
		eq(M().Cell({ [5] = 2 }, 5, 2), "on"); eq(M().Cell({ [5] = 2 }, 5, 1), "blocked"); eq(M().Cell({}, 0, 1), "off")
		eq(M().Cell({ [7] = 4 }, 7, 12), "on", "one DPS bit lights the DPS cell")
		-- the specs the roles mean: a druid wanted as tank shows Feral
		local specs = M().SpecsFor(11, 1)
		eq(#specs, 1); eq(specs[1].key, "FERAL"); eq(specs[1].role, "tank")
		eq(#M().SpecsFor(3, 8), 3, "a hunter's three trees")
		eq(#M().SpecsFor(0, 15), 0, "Any class has no specs")
		eq(#Mock.errors, 0)
	end)

	it("reads levels and a Discord invite as Guild Finder did", function()
		deepEq(M().LevelPatch(1), { minL = false }); deepEq(M().LevelPatch(99), { minL = 60 })
		deepEq({ M().ParseItemLevel("1200") }, { 999, "cut" }); deepEq({ M().ParseItemLevel("x") }, { nil, "invalid" })
		deepEq(M().ItemLevelPatch(0), { minI = false })
		local c = M().DiscordCheck("https://discord.gg/accord-guild")
		eq(c.state, "ok"); eq(c.code, "accord-guild"); eq(c.replace, "accord-guild")
		eq(M().DiscordCheck("http://example.com/x").reason, "link")
		eq(M().DiscordCheck("a").reason, "short")
		eq(M().DiscordCheck("bad code!").reason, "chars")
		eq(M().DiscordCheck("  ").state, "empty")
		eq(M().DiscordLink("accord-guild"), "https://discord.gg/accord-guild")
		eq(#Mock.errors, 0)
	end)

	it("switches parts in the draft, never Identity", function()
		local f = { pub = GP().DEFAULT_PUB }
		isNil(M().PartPatch(f, "identity", false))
		isNil(M().PartPatch(f, "nothing", true))
		f = M().Patch(f, M().PartPatch(f, "contact", true))
		truthy(M().PartOn(f, "contact"))
		f = M().Patch(f, M().PartPatch(f, "about", false))
		falsy(M().PartOn(f, "about")); truthy(M().PartOn(f, "identity"))
		eq(M().Clean({ pub = 0 }).pub, 1, "identity is added back")
		eq(#Mock.errors, 0)
	end)
end)

describe("the live preview is what a player outside the guild receives (the criterion of M20.3)", function()
	before_boot(setup(1))

	local function check(fields, stats)
		local held = GP():Get()
		local now = GetServerTime()
		local preview = M().Answer(fields, held, stats, now)
		local clean = M().Clean(fields)
		local rec = assert(GP():Commit(fields, held and held.rev, { pub = clean.pub, on = true }))
		local got = received(GP().Answer(GP():Get(), stats))
		deepEq(preview.p, got.p, "the profile, field by field")
		deepEq(keysOf(preview.p), keysOf(got.p))
		eq(preview.h, got.h, "the same fingerprint")
		eq(preview.at, got.at)
		deepEq(preview.st, got.st, "the same statistics")
		local opts = { name = "Accord", faction = "Horde", now = now, offset = 60 }
		deepEq(M().Card(preview, opts), M().Card(got, opts), "the panel's fields")
		deepEq(texts(Ed().PreviewLines(M().Card(preview, opts), { now = now })),
			texts(Ed().PreviewLines(M().Card(got, opts), { now = now })), "the lines shown")
		return rec, preview, got
	end

	it("matches at the first publication, after an edit and after switching parts", function()
		local stats = { m = 40, a7 = 12, u7lo = 7, u7hi = 9, max = 5, cls = { [1] = 4, [8] = 3, [11] = 5 } }
		local _, preview = check(draft({ pub = GP().DEFAULT_PUB + 64 }), stats)
		eq(preview.p.disc, nil, "Contact is off by default (Q142)")
		eq(preview.p.sub, "Friendly raiders"); notNil(preview.st)
		Mock.Advance(300)
		local _, p2 = check(draft({ desc = "A new description that is long enough to publish.", pub = GP().DEFAULT_PUB + 32 }), stats)
		eq(p2.p.disc, "accord-guild", "the link became its code"); isNil(p2.st, "Members off: no statistics")
		eq(p2.p.upd, GetServerTime(), "a change of the content is the update")
		Mock.Advance(300)
		local _, p3 = check(draft({ desc = "A new description that is long enough to publish.", pub = 1 + 4 }), stats)
		isNil(p3.p.desc); isNil(p3.p.rec); isNil(p3.p.minL)
		eq(p3.p.upd, p2.p.upd, "switching parts is not a change of the content (Q156)")
		eq(#Mock.errors, 0)
	end)

	it("never carries what the part switches leave out, nor the author, the revision or the parts", function()
		local _, preview, got = check(draft({ pub = 1 }), nil)
		deepEq(keysOf(got.p), { "emb", "first", "sub", "upd", "v" })
		isNil(preview.p.pub); isNil(preview.p.on); isNil(preview.p.author)
		eq(#Mock.errors, 0)
	end)

	it("matches the answer of another member who holds the synced record", function()
		local sim = Sim.new{ clients = 2, officers = { 1 }, latency = { 0.05, 0.2 }, seed = 31,
			setup = function(Mk) Mk.features = { discovery = true } end }
		sim:advance(200)
		local a1, a2 = sim:client(1):addon(), sim:client(2):addon()
		local E1 = a1.ProfileEditor
		E1:Load()
		E1:Set(draft({ pub = a1.GuildProfile.DEFAULT_PUB + 32 }))
		local preview = E1:Answer()
		truthy(E1:Commit())
		sim:advance(60)
		local rec = a2.Store:Get("gprofile", "profile")
		notNil(rec, "synced to the other member")
		local got = received(a2.GuildProfile.Answer(rec, nil))
		deepEq(preview.p, got.p); eq(preview.h, got.h)
	end)
end)

describe("the editor: draft, Publish, Save changes and Take back", function()
	before_boot(setup(1))

	it("keeps a draft on this computer per guild, never sent, until it is published", function()
		Ed():Load()
		Ed():Set({ sub = "Draft subtitle" })
		local d = Ed().Draft()
		eq(d.f.sub, "Draft subtitle"); isNil(GP():Get(), "nothing written yet")
		local key = A().GuildKey:Current()
		eq(A().Config:Get("char.gprofileDraft")[key].f.sub, "Draft subtitle")
		Ed().fields = nil
		eq(Ed():Load().sub, "Draft subtitle", "the draft comes back")
		Ed():Set(draft())
		local rec = Ed():Commit()
		truthy(rec); truthy(rec.on); eq(rec.sub, "Friendly raiders")
		isNil(Ed().Draft(), "published: the draft is gone")
		eq(#Mock.errors, 0)
	end)

	it("writes content, parts and publication in one revision (one of the 20 an hour, Q155)", function()
		Ed():Load()
		Ed():Set(draft({ pub = GP().DEFAULT_PUB + 32 }))
		local before = S():Get("gprofile", "profile")
		isNil(before)
		local rec = Ed():Commit()
		eq(rec.rev, 1, "one revision"); eq(rec.pub, GP().DEFAULT_PUB + 32); truthy(rec.on); notNil(rec.first)
		local again, why = Ed():Commit()
		isNil(again); eq(why, "unchanged")
		Ed():Set({ note = "Bring food" })
		rec = Ed():Commit()
		eq(rec.rev, 2); eq(rec.note, "Bring food")
		eq(#Mock.errors, 0)
	end)

	it("refuses an incomplete profile and sends the officer to the page", function()
		Ed():Load()
		Ed():Set({ sub = "Only a subtitle" })
		local rec, why = Ed():Commit()
		isNil(rec); eq(why, "incomplete"); eq(Ed().step, "about")
		eq(#Mock.errors, 0)
	end)

	it("says who saved meanwhile and saves over it only when asked", function()
		Ed():Load()
		Ed():Set(draft())
		truthy(Ed():Commit())
		Ed():Set({ note = "Mine" })
		-- another officer's revision arrives meanwhile
		local held = S():Get("gprofile", "profile")
		local other = {}
		for k, v in pairs(held) do other[k] = v end
		other.author, other.rev, other.time, other.note = OFF, held.rev + 1, GetServerTime(), "Theirs"
		eq(S():Receive("gprofile", { other }, "Boss", "GUILD"), 1)
		local rec, why = Ed():Commit()
		isNil(rec); eq(why, "changed"); eq(Ed().conflict, "Boss")
		eq(M().Action(M().View(Ed():Fields()), Ed():Context()).label, "Save over theirs")
		rec = Ed():Commit()
		truthy(rec); eq(rec.note, "Mine")
		eq(#Mock.errors, 0)
	end)

	it("without a draft, another officer's save shows at once and is never written back (review UI-04)", function()
		Ed():Load()
		Ed():Set(draft())
		truthy(Ed():Commit())
		isNil(Ed().Draft(), "nothing typed since")
		local held = S():Get("gprofile", "profile")
		local other = {}
		for k, v in pairs(held) do other[k] = v end
		other.author, other.rev, other.time, other.note = OFF, held.rev + 1, GetServerTime(), "Theirs"
		eq(S():Receive("gprofile", { other }, "Boss", "GUILD"), 1)
		eq(Ed():Fields().note, "Theirs", "the fields follow the record")
		falsy(Ed():Changed(), "nothing to save")
		local rec, why = Ed():Commit()
		isNil(rec); eq(why, "unchanged")
		eq(GP():Get().note, "Theirs")
		eq(#Mock.errors, 0)
	end)

	it("takes the profile back on the second click and keeps it for the next Publish", function()
		Ed():Load()
		Ed():Set(draft())
		truthy(Ed():Commit())
		eq(Ed():TakeBack(), "armed")
		truthy(GP():IsPublished(), "nothing yet")
		local rec = Ed():TakeBack()
		falsy(rec.on); eq(rec.sub, "Friendly raiders")
		isNil(GP().Answer(GP():Get(), nil), "the answer is `none`")
		eq(#Mock.errors, 0)
	end)

	it("discards the draft and shows the record held again", function()
		Ed():Load()
		Ed():Set(draft())
		truthy(Ed():Commit())
		Ed():Set({ sub = "Something else" })
		notNil(Ed().Draft())
		eq(Ed():PressDiscard(), "armed")
		notNil(Ed().Draft(), "the first click only asks (#488)")
		Mock.Advance(1)
		truthy(Ed():PressDiscard())
		isNil(Ed().Draft()); eq(Ed():Fields().sub, "Friendly raiders")
		eq(#Mock.errors, 0)
	end)
end)

describe("the editor for a member (DIS-05, Q141)", function()
	before_boot(setup(3))

	it("is not offered to a member, who cannot write", function()
		falsy(Ed().Visible())
		Ed():Load()
		Ed():Set(draft())
		local rec, why = Ed():Commit()
		isNil(rec); eq(why, "role")
		isNil(GP():Get())
		eq(#Mock.errors, 0)
	end)
end)

describe("the editor with the switch discovery off", function()
	before_boot(setup(1, { discovery = false }))

	it("is hidden with the switch discovery turned off", function()
		falsy(Ed().Visible())
		for _, p in ipairs(A().OfficersView.pages) do
			if p.id == "profile" then falsy(p.visible()) end
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("List in the realm catalogue (M24.6, SPEC-25 §16.2)", function()
	before_boot(setup(1, { discovery = true, catalog = true }))

	local function row()
		openPage()
		truthy(Ed():GoStep("publish"))
		return Ed().frame.pages.publish.catalog
	end

	it("is off and disabled until the profile is published, and says what it means", function()
		local r = row()
		notNil(r)
		falsy(r.switch:IsOn()); falsy(r.switch:IsEnabled())
		eq(r.what:GetText(), "Publish the profile first.")
		Mock.RunScript(r.switch, "OnEnter")
		contains(table.concat(A().Widgets.Tooltip.Lines(), " | "), "receive your public profile on their own")
		r.switch:Click()
		isNil(S():Get("gcat", "catalog"), "nothing written")
		eq(#Mock.errors, 0)
	end)

	it("writes gcat at once, outside the draft; Take back disables it and stops the listing", function()
		openPage()
		Ed():Set(draft())
		truthy(Ed():Commit())
		local r = row()
		truthy(r.switch:IsEnabled()); falsy(r.switch:IsOn())
		r.switch:Click()
		eq(S():Get("gcat", "catalog").on, true)
		truthy(A().GuildCatalog:Listed()); truthy(r.switch:IsOn()); isNil(Ed().Draft())
		r.switch:Click()
		eq(S():Get("gcat", "catalog").on, false)
		falsy(A().GuildCatalog:Listed()); falsy(r.switch:IsOn())
		r.switch:Click()
		Ed():TakeBack(); truthy(Ed():TakeBack())
		falsy(A().GuildCatalog:Listed(), "taking the profile back is enough")
		falsy(r.switch:IsEnabled()); truthy(r.switch:IsOn(), "the choice is kept")
		eq(#Mock.errors, 0)
	end)

	it("says why when a change is refused, and keeps the switch as the record", function()
		openPage()
		Ed():Set(draft())
		truthy(Ed():Commit())
		local r = row()
		for i = 1, 10 do truthy(Ed():SetCatalog(i % 2 == 1), "change " .. i) end
		r.switch:Click()
		falsy(r.switch:IsOn())
		contains(Ed().frame.status:GetText(), "Ten changes in an hour: wait a little.")
		eq(#Mock.errors, 0)
	end)
end)

describe("the Publish page with the switch catalog off", function()
	before_boot(setup(1, { discovery = true, catalog = false }))

	it("has no catalogue switch", function()
		openPage()
		truthy(Ed():GoStep("publish"))
		isNil(Ed().frame.pages.publish.catalog)
		eq(#Mock.errors, 0)
	end)
end)

describe("the editor in the demo mode", function()
	before_boot(setup(1))

	it("shows an invented profile in the demo and writes nothing (SPEC-25 §13)", function()
		Mock.Slash("/accord demo")
		truthy(Ed().Visible())
		Ed().fields = nil
		local f = Ed():Load()
		eq(f.sub, "Raids, dungeons and good company"); truthy(Ed().readOnly)
		falsy(Ed():Set({ sub = "x" }))
		local answer = Ed():Answer()
		notNil(answer.st, "the demo's statistics")
		isNil(GP():Get())
		Mock.Slash("/accord demo off")
		eq(#Mock.errors, 0)
	end)
end)

describe("the emblem: from the tabard or designed (SPEC-25 §3.5)", function()
	before_boot(setup(1, nil, { tabard = { backgroundColor = { r = 1, g = 0, b = 0 }, emblemColor = { r = 0, g = 0, b = 1 },
		emblemStyle = 12, borderColor = { r = 0, g = 1, b = 0 } } }))

	it("starts a new profile with the guild tabard's emblem", function()
		local tab = A().Compat.Guild.TabardInfo()
		notNil(tab)
		local emb, state = A().Emblem.ReadTabard()
		eq(state, "ok"); eq(emb.t, 1); eq(emb.e, 12)
		Ed().fields = nil
		deepEq(Ed():Load().emb, emb)
		eq(#Mock.errors, 0)
	end)

	it("draws a designed emblem in Accord's container, with the initial when a piece does not load", function()
		local f = A().Emblem.Create(UIParent, 96)
		local drawn = f:SetEmblem({ t = 2, e = 1006, b = 2, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D }, "Accord")
		eq(drawn.field, "media"); eq(drawn.border, "media"); eq(drawn.emblem, "media")
		notNil(f.fill); notNil(f.ring)
		isNil(f.tex.gloss); isNil(f.tex.frame)
		Mock.missingTextures[A().Assets.Media("emblem_sym_crown")] = true
		drawn = f:SetEmblem({ t = 2, e = 1006, gc = 0x1F3A58, ec = 0xE3B43D }, "Accord")
		eq(drawn.emblem, "initial"); eq(f.initial:GetText(), "A")
		Mock.missingTextures[A().Assets.Media("emblem_sym_crown")] = nil
		eq(#Mock.errors, 0)
	end)

	it("designs one in the dialog and gives it to the draft only on Done", function()
		Ed().fields = nil
		Ed():Load()
		local done
		local D = A().EmblemDesigner
		D:Open(nil, { name = "Accord", onDone = function(emb) done = emb end })
		truthy(D:IsOpen())
		truthy(D:Pick("e", 1003)); truthy(D:Pick("gc", 0x4A1414)); D:CycleBorder(1)
		local n = 0
		local r = D:Random(function(k) n = n + 1 return (n % k) + 1 end)
		eq(r.t, 2)
		truthy(D:Pick("e", 1001))
		D:Page(2)
		isNil(done)
		local emb = D:Done()
		falsy(D:IsOpen()); deepEq(done, emb); eq(emb.e, 1001)
		D:Open(emb, { onDone = function() error("Cancel must not call onDone") end })
		D:Close()
		eq(#Mock.errors, 0)
	end)
end)

describe("the page in the Officers destination (SPEC-25 §4, §11)", function()
	before_boot(setup(1))

	it("shows the seven pages with what is missing, the form and the preview", function()
		local f = openPage()
		notNil(f)
		local menu = f.menu
		eq(#menu.ids, 7); eq(menu.ids[1], "identity"); eq(menu.ids[7], "publish")
		eq(A().Shell.PAGE_ICONS["officers:profile"], "workspace_premium")
		eq(A().Shell.PAGE_HELP["officers:profile"], "PAGEHELP_OFF_PROFILE")
		eq(f.heading:GetText(), "Identity")
		eq(f.main:GetLabel(), "Publish")
		falsy(f.main:IsEnabled(), "nothing written yet")
		for _, id in ipairs({ "about", "activity", "recruitment", "requirements", "contact", "publish" }) do
			truthy(Ed():GoStep(id)); eq(f.heading:GetText(), M().StepLabel(id))
		end
		eq(#Mock.errors, 0)
	end)

	-- #552: the grid is built only while recruiting, so walking the pages with an empty draft never made a cell
	it("paints the class and role grid, selects a cell and shows its tooltip (#552)", function()
		local f = openPage()
		Ed():Set(draft())
		truthy(Ed():GoStep("recruitment"))
		local row = f.pages.recruitment.rows[1]
		local cell = row.cells[1]
		falsy(cell.selected)
		cell:Click()
		truthy(cell.selected, "the cell clicked is painted as selected")
		eq(type(cell.label), "table", "the chip keeps its own text")
		Mock.RunScript(cell, "OnEnter")
		contains(table.concat(A().Widgets.Tooltip.Lines(), " | "), row.className .. " · " .. M().RoleColumns()[1].text)
		cell:Click()
		falsy(cell.selected)
		eq(#Mock.errors, 0)
	end)

	it("follows what is typed: the draft, the counter and the preview", function()
		local f = openPage()
		Ed():GoStep("identity")
		local p = f.pages.identity
		Mock.TypeInto(p.sub.edit, "Friendly raiders")
		eq(Ed():Fields().sub, "Friendly raiders")
		eq(p.subCount:GetText(), "16/60")
		local found
		for _, l in ipairs(Ed().previewLines) do if l.id == "sub" then found = l.text end end
		eq(found, "Friendly raiders", "the preview follows the draft")
		Ed():Set(draft())
		Ed():GoStep("publish")
		truthy(f.main:IsEnabled())
		f.main:Click()
		truthy(GP():IsPublished())
		eq(f.main:GetLabel(), "Save changes"); falsy(f.main:IsEnabled())
		eq(#Mock.errors, 0)
	end)

	it("moves with Tab between the fields of a page", function()
		local f = openPage()
		Ed():GoStep("requirements")
		local p = f.pages.requirements
		p.level.edit:SetFocus()
		p.level.edit:GetScript("OnTabPressed")(p.level.edit)
		truthy(p.ilvl.edit:HasFocus())
		p.note.edit:GetScript("OnTabPressed")(p.note.edit)
		truthy(p.level.edit:HasFocus(), "from the last back to the first")
		eq(#Mock.errors, 0)
	end)

	it("puts the preview behind a button in a narrow page", function()
		local f = openPage()
		f.card:SetWidth(500)
		Ed():Layout()
		falsy(Ed().wide); truthy(f.toggle:IsShown()); falsy(f.preview:IsShown())
		f.toggle:Click()
		truthy(f.preview:IsShown()); falsy(f.form:IsShown())
		f.card:SetWidth(900)
		Ed():Layout()
		truthy(f.preview:IsShown()); truthy(f.form:IsShown()); falsy(f.toggle:IsShown())
		eq(#Mock.errors, 0)
	end)
	it("under 700 points the steps are a field in the card's first row, and the card takes the page (#755, step 4)", function()
		local f = openPage()
		f:SetWidth(1000)
		Ed():Layout()
		truthy(f.menu:IsShown()); falsy(f.pick and f.pick:IsShown())
		local _, rel = f.card:GetPoint(1)
		eq(rel, f.menu, "the card is beside the menu")
		Ed():GoStep("activity")
		local step = Ed().step
		local moved, clear = 0, f.card.ClearAllPoints
		f.card.ClearAllPoints = function(self, ...) moved = moved + 1 return clear(self, ...) end
		f:SetWidth(650)
		Ed():Layout()
		falsy(f.menu:IsShown()); truthy(f.pick:IsShown())
		eq(moved, 1, "the card moves once when the width crosses 700")
		Ed():Layout(); Ed():Layout()
		eq(moved, 1, "and not again at the same width")
		_, rel = f.card:GetPoint(1)
		eq(rel, f, "the card has the whole page")
		eq(Ed().step, step, "the step is still open")
		eq(f.pick:Selected(), step, "the field says which")
		eq(#f.pick.choices, #M().STEPS, "every step is in the field")
		eq(select(5, f.form:GetPoint(1)), -(Ed().PAD + A().Widgets.PICK_ROW), "the form starts under the field")
		f.pick:Select("identity")
		eq(Ed().step, "identity"); eq(f.menu.active, "identity", "a choice in the field is the menu's")
		f:SetWidth(1000)
		Ed():Layout()
		truthy(f.menu:IsShown()); falsy(f.pick and f.pick:IsShown())
		eq(moved, 2)
		eq(select(5, f.form:GetPoint(1)), -Ed().PAD)
		eq(#Mock.errors, 0)
	end)
end)
