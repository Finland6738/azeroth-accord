-- The guild's public profile data (M20.2; SPEC-25 §3-§5, §10, §13; ADR 0035; SPEC-10 Q141, Q142, Q146, Q151, Q155-Q157):
-- the lists, texts, emblem and checks ported from Guild Finder, the record `gprofile` written only by officers, the
-- parts and the closed list of what is public (a switched-off part is never in the answer), the 7-day statistics
-- without names, the switch `discovery` (off by default), the summary of its own, the size and the sync between clients.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function GP() return AzerothAccord.GuildProfile end
local function ST() return AzerothAccord.GuildStats end
local function E() return AzerothAccord.ProfileEnums end
local function N() return AzerothAccord.Normalize end
local function EM() return AzerothAccord.Emblems end

local ME, BOB, BOBALT, ANN, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000A44",
	"Player-1-00000C0C"
local OLD = "Player-1-00000D0D"

local function setup(rank, features)
	return function(Mk)
		Mk.features = features or { discovery = true }
		Mk.guild.Set{ name = "Accord", myRank = rank, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Bobalt", level = 30, class = "PRIEST", rank = 4, guid = BOBALT, online = false, lastOnline = { 0, 0, 2, 0 } },
			{ name = "Ann", level = 60, class = "PRIEST", rank = 3, guid = ANN, online = false, lastOnline = { 0, 0, 3, 0 } },
			{ name = "Boss", level = 60, class = "PALADIN", rank = 1, guid = OFF, online = true },
			{ name = "Gone", level = 12, class = "ROGUE", rank = 4, guid = OLD, online = false, lastOnline = { 0, 1, 0, 0 } },
		} }
	end
end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target }
		return original(self, dist, msg, opts)
	end
	return out
end

local function ofType(list, t)
	local out = {}
	for _, e in ipairs(list) do if e.msg.t == t then out[#out + 1] = e end end
	return out
end

local function keys(t)
	local out = {}
	for k in pairs(t or {}) do out[#out + 1] = tostring(k) end
	table.sort(out)
	return out
end

-- A complete profile, as the editor of M20.3 would send it.
local function content(extra)
	local f = { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 0, note = "Be kind", disc = "accord-guild" }
	for k, v in pairs(extra or {}) do f[k] = v end
	return f
end

-- A record with every field, as a receiver holds it.
local function full(fields)
	local rec = { id = "profile", author = OFF, rev = 1, time = GetServerTime(), on = true, pub = 127, first = 1767225600,
		upd = 1767312000, v = 1 }
	for k, v in pairs(content()) do rec[k] = v end
	for k, v in pairs(fields or {}) do rec[k] = v end
	return rec
end

describe("the public profile's lists and texts, ported from Guild Finder", function()
	before_boot(setup(1))

	it("keeps Guild Finder's ids: languages, activities, commitment, the four roles and the class-role table (Q151)", function()
		eq(E().LANGUAGE_COUNT, 29, "nine of Guild Finder and twenty of #406"); eq(E().LanguageBit(5), 16)
		eq(E().LanguageBit(10), 512, "the new ones come after Other (9), no index moves"); isNil(E().LanguageBit(30))
		eq(E().LANGUAGES[9].key, "other"); eq(E().LANGUAGES[21].key, "fil")
		eq(E().ACTIVITY_COUNT, 13); truthy(E().IsActivity(13)); falsy(E().IsActivity(14))
		local offered = E().Offered()
		eq(#offered, 12, "Housing waits for the in-game check (Q157)"); eq(offered[12], 12)
		eq(E().FilterRoles(1, 15), 1 + 4, "a warrior tanks or deals melee damage")
		eq(E().FilterRoles(0, 31), 15, "any class: only the range")
		eq(E().AccordRole(4), "dps"); eq(E().AccordRole(8), "dps"); eq(E().AccordRole(1), "tank")
		eq(E().LanguageLabel(5), "Italian"); eq(E().LanguageShort(5), "IT"); eq(E().ActivityLabel(11), "Social & Chat")
		eq(E().PaceLabel(3), "Hardcore"); eq(E().RecruitingLabel(2), "Recruiting: selected classes only")
		eq(E().RoleLabel(8), "Ranged DPS"); eq(GP().PartLabel("members"), "Members")
		eq(#Mock.errors, 0)
	end)

	it("round-trips every language code through the record, and drops one of a newer client (#406)", function()
		local D = A().Discovery
		for i = 1, E().LANGUAGE_COUNT do
			local bit = E().LanguageBit(i)
			local clean = GP().Sanitize(content({ lang1 = i, lang = bit }))
			eq(clean.lang1, i, E().LANGUAGES[i].key); eq(clean.lang, bit, E().LANGUAGES[i].key)
			local seen = D.CleanProfile(full({ lang1 = i, lang = bit }))
			eq(seen.lang1, i, E().LANGUAGES[i].key); eq(seen.lang, bit, E().LANGUAGES[i].key)
			truthy(E().LanguageLabel(i) ~= nil and E().LanguageShort(i) ~= nil)
		end
		local newer = 2 ^ E().LANGUAGE_COUNT   -- the first bit this client does not know
		local mixed = D.CleanProfile(full({ lang1 = E().LANGUAGE_COUNT + 1, lang = 16 + newer }))
		eq(mixed.lang, 16, "the known ones stay"); eq(mixed.lang1, 5)
		local only = D.CleanProfile(full({ lang1 = E().LANGUAGE_COUNT + 1, lang = newer }))
		isNil(only.lang); isNil(only.lang1); eq(only.sub, "Friendly raiders", "the rest of the profile is read")
		eq(#Mock.errors, 0)
	end)

	it("offers every language once in the filter and the application form, to be searched (#406)", function()
		local filter, form = A().DiscoveredView.Choices("langs"), A().ApplyModel.LanguageChoices()
		eq(#filter, E().LANGUAGE_COUNT + 1); eq(#form, E().LANGUAGE_COUNT + 1)
		local seen = {}
		for n, i in ipairs(E().LanguageOrder()) do
			eq(form[n + 1].id, i); eq(filter[n + 1].id, E().LanguageBit(i))
			falsy(seen[i]); seen[i] = true
		end
		eq(form[#form].id, E().OTHER_LANGUAGE)
		eq(#Mock.errors, 0)
	end)

	it("counts and cuts UTF-8 characters, and folds names for sorting", function()
		eq(N().Utf8Len("àèì"), 3); eq(N().Utf8Sub("àèìòù", 2, 3), "èì")
		eq(N().SortKey("Ærø Ünïon"), "aerounion")
		truthy(N().Compare("alpha", "Beta")); truthy(N().Matches("Les Égarés", "egar"))
		eq(#Mock.errors, 0)
	end)

	it("cleans texts as Guild Finder: no controls, `|` doubled, trimmed, cut in characters and lines", function()
		eq(GP().CleanText("  |cffff0000Red|r\1  ", 60), "||cffff0000Red||r")
		eq(GP().CleanText("||", 60), "||", "an escaped pipe stays")
		local long = string.rep("é", 70)
		eq(N().Utf8Len(GP().CleanText(long, 60)), 60)
		local lines = {}
		for i = 1, 15 do lines[i] = "line " .. i end
		local desc = GP().CleanText(table.concat(lines, "\r\n"), 500, true)
		eq(select(2, desc:gsub("\n", "")), 11, "twelve lines at most")
		eq(GP().CleanText("a" .. string.rep("|", 3), 2), "a", "a cut escape loses its odd pipe")
		eq(#Mock.errors, 0)
	end)

	it("takes the Discord invite code from a link, never anything else", function()
		eq(GP().ExtractDiscordCode("https://discord.gg/abc-123?x=1"), "abc-123")
		eq(GP().ExtractDiscordCode("www.discord.com/invite/Guild/"), "Guild")
		eq(select(2, GP().ExtractDiscordCode("https://evil.example/abc")), "invalid")
		eq(select(2, GP().ExtractDiscordCode("ab|c")), "invalid")
		eq(select(2, GP().ExtractDiscordCode("  ")), "empty")
		eq(GP().DiscordUrl("abc-123"), "https://discord.gg/abc-123"); isNil(GP().DiscordUrl("x"))
		eq(#Mock.errors, 0)
	end)

	it("sanitizes a record: unknown fields out, values in their lists, and again changes nothing", function()
		local raw = content({ sub = "Sub|", tags = { 1, 1, 99, 2, 3, 4 }, want = { [1] = 2 + 4, [3] = 1, [0] = 16 + 8 },
			lang1 = 5, lang = 1, disc = "discord.gg/abc", minI = 5000, zz = "secret", cont = { "Bob" }, own = "deadbeef" })
		local clean, issues = GP().Sanitize(raw)
		isNil(clean.zz); isNil(clean.cont); isNil(clean.own); isNil(clean.minI)
		eq(clean.sub, "Sub||")
		deepEq(clean.tags, { 1, 2, 3 })
		deepEq(clean.want, { [0] = 8, [1] = 4 }, "a warrior does not heal, a hunter does not tank")
		eq(clean.lang, 1 + 16, "the main language joins the mask")
		eq(clean.disc, "abc")
		truthy(#issues > 0)
		local again, more = GP().Sanitize(clean)
		deepEq(again, clean); eq(#more, 0)
		eq(#Mock.errors, 0)
	end)

	it("checks emblems: pieces, colours, the tabard and a readable random design", function()
		deepEq(EM().Sanitize({ t = 2, e = 1006, gc = 0x1F3A58, x = 1 }), { t = 2, e = 1006, gc = 0x1F3A58 })
		isNil(EM().Sanitize({ t = 3, e = 1 })); isNil(EM().Sanitize({ t = 1 }), "no piece"); isNil(EM().Sanitize({ t = 1, e = 5000 }))
		local tab = EM().FromTabardInfo({ backgroundColor = { r = 1, g = 0, b = 0 }, emblemColor = { r = 0, g = 0, b = 1 },
			emblemStyle = 12, borderColor = 0x00FF00 })
		deepEq(tab, { t = 1, e = 12, b = 0, gc = 0xFF0000, ec = 0x0000FF, bc = 0x00FF00 })
		local n = 0
		local rnd = EM().Random(function(k) n = n + 1 return (n % k) + 1 end)
		truthy(EM().Sanitize(rnd)); eq(rnd.t, 2)
		local layers = EM().Layers(rnd, 96, "Accord")
		eq(#layers.layers, 3, "field, border, emblem: no gloss and no metal frame (SPEC-25 §3.5)"); eq(layers.tier, 96)
		for _, l in ipairs(layers.layers) do truthy(l.id ~= "gloss" and l.id ~= "frame") end
		eq(EM().Initial("Ærø"), "Æ")
		eq(#Mock.errors, 0)
	end)
end)

describe("what is public (DIS-01): a switched-off part is never in the answer", function()
	before_boot(setup(1))

	it("gives nothing while the profile is not published (DIS-04)", function()
		isNil(GP().Public(full({ on = false })))
		isNil(GP().Answer(full({ on = false }), { m = 50, a7 = 20 }))
		eq(#Mock.errors, 0)
	end)

	it("copies only Identity and the service fields when every part is off, whatever else the record holds", function()
		local rec = full({ pub = 0, zz = "secret", cont = { "Bob" }, apps = true, note = "|cffff0000x" })
		local p = GP().Public(rec)
		deepEq(keys(p), { "emb", "first", "sub", "upd", "v" })
		local ans = GP().Answer(rec, { m = 50, a7 = 20, u7lo = 8, u7hi = 12, max = 9, cls = { [1] = 3 } })
		deepEq(keys(ans), { "at", "h", "p" }, "no statistics with Members off")
		eq(ans.at, 1767312000); eq(#ans.h, 8)
		eq(#Mock.errors, 0)
	end)

	it("adds exactly the fields of each part switched on, and no author, revision or time", function()
		for _, part in ipairs(GP().PARTS) do
			local p = GP().Public(full({ pub = part.bit == 1 and 1 or 1 + part.bit }))
			local want = { "emb", "first", "sub", "upd", "v" }
			-- `bg` (M20.7) is an Identity field this content leaves out: the default banner
			for _, f in ipairs(part.fields) do if f ~= "sub" and f ~= "emb" and f ~= "bg" then want[#want + 1] = f end end
			table.sort(want)
			deepEq(keys(p), want, part.key)
			isNil(p.author); isNil(p.rev); isNil(p.time); isNil(p.id); isNil(p.pub); isNil(p.on)
		end
		eq(GP().Public(full({ pub = 1 + 32 })).disc, "accord-guild")
		eq(#Mock.errors, 0)
	end)

	it("copies, so a change of the answer never touches the record", function()
		local rec = full()
		local p = GP().Public(rec)
		p.want[5] = 15; p.tags[1] = 9
		eq(rec.want[5], 2); eq(rec.tags[1], 1)
		eq(#Mock.errors, 0)
	end)

	it("carries the statistics only with Members on and at least five active characters, numbers only (Q146)", function()
		local st = { m = 50, a7 = 20, u7lo = 8, u7hi = 12, max = 9, cls = { [1] = 3, [8] = 2 }, names = { "Bob" } }
		local ans = GP().Answer(full({ pub = 127 }), st)
		deepEq(ans.st, { m = 50, a7 = 20, u7lo = 8, u7hi = 12, max = 9, cls = { [1] = 3, [8] = 2 } })
		isNil(GP().Answer(full({ pub = 127 }), { m = 50, a7 = 4 }).st)
		isNil(GP().Answer(full({ pub = 127 }), nil).st)
		eq(#Mock.errors, 0)
	end)

	it("gives the same fingerprint for the same profile on every client, another for another", function()
		local a, b = GP().Public(full()), GP().Public(full())
		eq(GP().Print(a), GP().Print(b))
		local c = GP().Public(full({ sub = "Other" }))
		truthy(GP().Print(a) ~= GP().Print(c))
		eq(#Mock.errors, 0)
	end)
end)

describe("the record `gprofile`: an officer", function()
	before_boot(setup(1))

	it("saves the content unpublished, with the default parts (Q142)", function()
		truthy(GP():CanWrite())
		local rec = GP():Save(content({ disc = "https://discord.gg/accord-guild" }))
		truthy(rec)
		eq(rec.on, false); eq(rec.pub, GP().DEFAULT_PUB); eq(rec.v, 1); eq(rec.disc, "accord-guild")
		isNil(rec.first); eq(rec.upd, rec.time)
		falsy(GP().PartOn(rec, "contact")); falsy(GP().PartOn(rec, "members")); truthy(GP().PartOn(rec, "about"))
		falsy(GP():IsPublished())
		isNil(GP().Public(rec))
		eq(#Mock.errors, 0)
	end)

	it("publishes only a complete profile, and keeps `first` for ever (Q156)", function()
		truthy(GP():Save({ sub = "Short" }))
		local _, why, missing = GP():Publish(true)
		eq(why, "incomplete")
		deepEq(missing, { "desc", "lang1", "pace", "tags", "want" })
		truthy(GP():Save(content()))
		local rec = GP():Publish(true)
		truthy(rec.on); notNil(rec.first)
		local first, upd = rec.first, rec.upd
		Mock.Advance(120)
		rec = GP():Publish(false)
		falsy(rec.on); eq(rec.sub, "Friendly raiders", "taking it back keeps the fields")
		Mock.Advance(120)
		rec = GP():Publish(true)
		eq(rec.first, first); eq(rec.upd, upd, "publishing is not a change of the content")
		local _, why2 = GP():Save(content({ desc = "Too short" }))
		eq(why2, "incomplete", "a published profile stays complete")
		eq(#Mock.errors, 0)
	end)

	it("switches parts, never Identity, and writes nothing for the same content", function()
		eq(select(2, GP():SetPart("members", true)), "missing")
		truthy(GP():Save(content()))
		local rev = S():Get("gprofile", "profile").rev
		truthy(GP():Save(content()))
		eq(S():Get("gprofile", "profile").rev, rev, "the same content: nothing written")
		eq(select(2, GP():SetPart("identity", false)), "identity")
		eq(select(2, GP():SetPart("nothing", true)), "part")
		local rec = GP():SetPart("contact", true)
		truthy(GP().PartOn(rec, "contact"))
		rec = GP():SetPart("about", false)
		falsy(GP().PartOn(rec, "about"))
		eq(#Mock.errors, 0)
	end)

	it("refuses a save over another officer's revision, and more than PER_HOUR revisions an hour (Q155)", function()
		local rec = GP():Save(content())
		local _, why = GP():Save(content({ sub = "New" }), rec.rev - 1)
		eq(why, "changed")
		for i = 1, GP().PER_HOUR - 1 do truthy(GP():Save(content({ sub = "Sub " .. i })), i) end
		eq(select(2, GP():Save(content({ sub = "One more" }))), "rate")
		Mock.Advance(3601)
		truthy(GP():Save(content({ sub = "Later" })))
		eq(#Mock.errors, 0)
	end)

	it("fits the largest profile in 2560 B and its answer under 2.5 KB (SPEC-25 §3.3, Q158)", function()
		local want = {}
		for _, id in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do want[id] = E().ValidRoles(id) end
		want[0] = 15
		local big = content({ sub = string.rep("é", 60), desc = string.rep("ñ", 500), note = string.rep("ü", 120),
			disc = string.rep("a", 32), tags = { 1, 2, 3 }, lang = 511, minI = 999, want = want })
		local rec = GP():Save(big)
		truthy(rec, "saved")
		local size = A().Config.EstimateSize(rec)
		T.log(("gprofile: the largest record is %d B"):format(size))
		truthy(size <= GP().BYTES, size)
		rec = GP():SetPart("members", true)
		local ans = GP().Answer(GP():Publish(true) or rec, { m = 1000, a7 = 1000, u7lo = 400, u7hi = 1000, max = 1000,
			cls = { [1] = 111, [2] = 111, [3] = 111, [4] = 111, [5] = 111, [7] = 111, [8] = 111, [9] = 111, [11] = 112 } })
		local asize = A().Config.EstimateSize(ans) + 60   -- with `g`, `f` and the message type of M20.4
		T.log(("gprofile: the largest answer is about %d B"):format(asize))
		truthy(asize <= 2560, asize)
		eq(#Mock.errors, 0)
	end)

	it("carries the raid progress and the activity numbers, and the largest answer stays within 3.6 KB (#399, #400)", function()
		local want = {}
		for _, id in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do want[id] = E().ValidRoles(id) end
		want[0] = 15
		local big = content({ sub = string.rep("é", 60), desc = string.rep("ñ", 500), note = string.rep("ü", 120),
			disc = string.rep("a", 32), tags = { 1, 2, 3 }, lang = E().LANGUAGE_MASK, minI = 999, want = want })
		truthy(GP():Save(big))
		local rec = GP():SetPart("members", true)
		rec = GP():Publish(true) or rec
		truthy(GP().PartOn(rec, "raids")); truthy(GP().PartOn(rec, "numbers"))
		-- every boss of every raid killed, with forty guild members, on a five-digit day
		local rp = {}
		for _, raid in ipairs(A().RaidProgress.RAIDS) do
			for _, boss in ipairs(raid.bosses) do rp[#rp + 1] = boss[1] rp[#rp + 1] = 700 rp[#rp + 1] = 40 end
		end
		local gs = { w = { 210, 350, 3500, 2100, 420 }, t = { 9999999, 9999999, 9999999, 9999999, 9999999 }, n = 1000, s = 700 }
		local stats = { m = 1000, a7 = 1000, u7lo = 400, u7hi = 1000, max = 1000,
			cls = { [1] = 111, [2] = 111, [3] = 111, [4] = 111, [5] = 111, [7] = 111, [8] = 111, [9] = 111, [11] = 112 } }
		local ans = GP().Answer(rec, stats, { rp = rp, gs = gs })
		eq(type(ans.rp), "string", "the raid progress travels as one short text")
		eq(#A().RaidProgress.Decode(ans.rp), 3 * 59); eq(ans.gs.n, 1000)
		local asize = A().Config.EstimateSize(ans) + 60
		T.log(("gprofile: the largest answer with the raid progress and the numbers is about %d B"):format(asize))
		truthy(asize <= 3600, asize)
		-- a part switched off leaves them out; a client up to 0.23 reads a closed list and ignores them
		rec = GP():SetPart("raids", false)
		isNil(GP().Answer(rec, stats, { rp = rp, gs = gs }).rp)
		rec = GP():SetPart("numbers", false)
		isNil(GP().Answer(rec, stats, { rp = rp, gs = gs }).gs)
		eq(#Mock.errors, 0)
	end)

	it("keeps a summary of its own, sent only when the guild holds the record (sparse)", function()
		eq(S().SummaryKind("gprofile"), "gprofile")
		local sent = capture()
		A().Sync:SendHello()
		isNil(ofType(sent, "HELLO")[1].msg.gp, "nothing published, nothing paid")
		truthy(GP():Save(content()))
		A().Sync:SendHello()
		local hello = ofType(sent, "HELLO")[2].msg
		eq(#hello.gp, A().Sync.ENTRY)
		eq(#(hello.c or ""), 0, "nothing of it in the census's summary")
		eq(#Mock.errors, 0)
	end)

	it("shows the officer the profile's row in What I share", function()
		truthy(GP():Save(content()))
		local row
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "gprofile" then row = r end end
		truthy(row, "the row")
		eq(row.lines[2], LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")["SHARE_GPROFILE_NOT_PUBLISHED"])
		eq(#Mock.errors, 0)
	end)
end)

describe("the record `gprofile`: a member (DIS-05, Q141)", function()
	before_boot(setup(3))

	it("cannot write the profile, and takes it only from an officer", function()
		falsy(GP():CanWrite())
		eq(select(2, GP():Save(content())), "authority")
		eq(select(2, GP():Publish(true)), "authority")
		eq(select(2, GP():SetPart("members", true)), "authority")
		isNil(S():Get("gprofile", "profile"))
		eq(S():Receive("gprofile", { full({ author = BOB }) }, "Bob", "GUILD"), 0, "a member's own record")
		eq(S():Receive("gprofile", { full() }, "Bob", "GUILD"), 0, "no relay by a member")
		eq(S():Receive("gprofile", { full({ zz = 1 }) }, "Boss", "GUILD"), 0, "an unknown field")
		eq(S():Receive("gprofile", { full({ sub = "a|b" }) }, "Boss", "GUILD"), 0, "a text not cleaned")
		eq(S():Receive("gprofile", { full({ id = "other" }) }, "Boss", "GUILD"), 0, "another id")
		eq(S():Receive("gprofile", { full({ desc = string.rep("x", 501) }) }, "Boss", "GUILD"), 0, "too long")
		eq(S():Receive("gprofile", { full() }, "Boss", "GUILD"), 1)
		eq(GP():Get().sub, "Friendly raiders"); truthy(GP():IsPublished())
		eq(S():Receive("gprofile", { full({ rev = 2, apps = true }) }, "Boss", "GUILD"), 1, "`apps` is known already (M22)")
		eq(#Mock.errors, 0)
	end)

	it("takes at most PER_HOUR revisions of an officer an hour (Q155)", function()
		for i = 1, GP().PER_HOUR do eq(S():Receive("gprofile", { full({ rev = i }) }, "Boss", "GUILD"), 1, i) end
		eq(S():Receive("gprofile", { full({ rev = GP().PER_HOUR + 1 }) }, "Boss", "GUILD"), 0)
		eq(#Mock.errors, 0)
	end)

	it("does not see the officers' row in What I share", function()
		for _, r in ipairs(A().ShareModel.Describe()) do truthy(r.id ~= "gprofile", r.id) end
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch discovery turned off", function()
	before_boot(setup(1, { discovery = false }))

	it("writes, accepts and sends nothing of the profile", function()
		eq(A().Features.discovery, false)
		falsy(A().Features.On("discovery"))
		falsy(GP():CanWrite())
		eq(select(2, GP():Save(content())), "off")
		eq(S():Receive("gprofile", { full() }, "Boss", "GUILD"), 0)
		isNil(GP():Get())
		local sent = capture()
		A().Sync:SendHello()
		isNil(ofType(sent, "HELLO")[1].msg.gp)
		for _, r in ipairs(A().ShareModel.Describe()) do truthy(r.id ~= "gprofile", r.id) end
		eq(#Mock.errors, 0)
	end)
end)

describe("the 7-day statistics (SPEC-25 §3.4, Q146)", function()
	before_boot(setup(1))

	it("count the active characters, the classes and those at the highest level, from the roster", function()
		local rows = { { level = 60, classFile = "MAGE", online = true }, { level = 60, classID = 5, lastOnlineHours = 10 },
			{ level = 30, classFile = "PRIEST", lastOnlineHours = 167 }, { level = 60, classFile = "ROGUE", lastOnlineHours = 168 } }
		deepEq(ST().FromRoster(rows, 60, ST().ClassMap()), { m = 4, a7 = 3, max = 2, cls = { [8] = 1, [5] = 2 } })
		eq(select(1, ST().UniqueRange(6, { a = 2, b = 1 })), 3)
		eq(select(2, ST().UniqueRange(6, { a = 2, b = 1 })), 5)
		eq(select(2, ST().UniqueRange(2, { a = 1, b = 1, c = 1 })), 2, "never above a7")
		eq(#Mock.errors, 0)
	end)

	it("join the characters of one Accord account, and carry no name, GUID or time", function()
		local t = GetServerTime()
		for _, g in ipairs({ BOB, BOBALT }) do   -- one account, by the mutual list
			S():Records("accounts")[g] = { id = g, author = g, rev = 1, time = t, token = "TB", chars = { { guid = BOB }, { guid = BOBALT } } }
		end
		S():Records("accounts")[ANN] = { id = ANN, author = ANN, rev = 1, time = t, token = "TA", chars = { { guid = ANN } } }
		S():Records("accounts")[ME] = nil   -- this character without Accord's record: counted apart
		A().Accounts:MarkDirty()
		local st = ST():Compute()
		eq(st.m, 6); eq(st.a7, 5, "Gone was last online a month ago")
		eq(st.u7lo, 3, "Bob's account, Ann, and at least one more"); eq(st.u7hi, 4, "Boss and this character apart")
		eq(st.max, 4)
		for k, v in pairs(st) do
			if k == "cls" then for id, n in pairs(v) do eq(type(id), "number"); eq(type(n), "number") end
			else eq(type(v), "number", k) end
		end
		local ans = ST().ForAnswer(st)
		deepEq(keys(ans), { "a7", "cls", "m", "max", "u7hi", "u7lo" })
		eq(#Mock.errors, 0)
	end)

	it("are cached an hour, and kept back below five active characters", function()
		local a = ST():Current()
		Mock.guild.Set{ name = "Accord", myRank = 1, members = { { name = "Bob", guid = BOB, online = true } } }
		deepEq(ST():Current(), a, "the copy of the hour")
		ST():Invalidate()
		local small = ST():Current()
		eq(small.a7, 2)
		isNil(ST().ForAnswer(small))
		eq(#Mock.errors, 0)
	end)
end)

describe("the public profile between clients", function()
	it("reaches every member inside the guild, also who logs in later", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 },
			setup = function(Mk) Mk.features = { discovery = true } end, latency = { 0.05, 0.3 }, seed = 20 }
		sim:advance(200)
		local function sub(i)
			local rec = sim:client(i):addon().Store:Get("gprofile", "profile")
			return rec and rec.sub
		end
		local G1 = sim:client(1):addon().GuildProfile
		sim:resetStats()
		truthy(G1:Save(content()))
		truthy(G1:Publish(true))
		sim:advance(60)
		local st = sim:stats()
		T.log(("gprofile: saving and publishing sent %d B in %d messages (GUILD %d B, WHISPER %d B)"):format(st.sent.bytes,
			st.sent.msgs, st.byDist.GUILD.bytes, st.byDist.WHISPER.bytes))
		eq(sub(2), "Friendly raiders", "pushed to who is online")
		truthy(sim:client(2):addon().GuildProfile:IsPublished())
		sim:client(3):login()
		sim:advance(1500)
		eq(sub(3), "Friendly raiders", "asked for by who comes later")
	end)

	it("keeps the BHELLO of 1000 authors with the summary gpb within 720 B (SPEC-10 Q117)", function()
		local sim = Sim.new{ clients = 2, officers = { 1 }, latency = { 0.1, 0.1 }, seed = 21,
			setup = function(M) M.features = { discovery = true } end }
		sim:advance(5)
		local ad = sim:client(1):addon()
		local Sy, groups = ad.Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, k in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= k[3] then add(k[2](guid), k[1]) end
			end
			if i <= 40 then
				for _, k in ipairs(Sy.OWN) do add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.20.0", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		truthy(msg.gpb ~= nil)
		local wire = ad.Codec:Encode("BHELLO", msg)
		T.log(("gprofile: a BHELLO with every summary and gpb is %d B"):format(#wire))
		truthy(#wire <= 735, "BHELLO " .. #wire)   -- 735 B since the summary of the cooldowns (#522, SPEC-10 Q327); 720 B before (Q117)
	end)
end)
