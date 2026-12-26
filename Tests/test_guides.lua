-- The guides of the set `buildkit` and the Guides page (M18.12; SPEC-24 §7.4, §7.5, §10; ADR 0034): the shape and the
-- limits of a guide (the handbook's text, cleaned, without web addresses, SPEC-10 Q118); only officers write it;
-- class, content and creation fixed; conflicts; a removed guide forgotten after 30 days; the guild's limits (40, 8 per
-- class, 48 000 bytes) refused on save and kept but not shown on receipt; the page (list, chips with All specs, the
-- reader with no links) and the officers' editor (a pasted address turns Save off and says why); an officer's guide
-- reaches a member and reads the same, a link is refused, a member cannot write one (the criterion); a `v0.18` client
-- receives nothing of it.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function K() return AzerothAccord.BuildKit end
local function BS() return AzerothAccord.BuildsShell end
local function V() return AzerothAccord.GuidesView end
local function E() return AzerothAccord.GuideEditor end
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

local BODY = "# Opening\nPull with the tank.\n\n## Rotation\n- Bloodthirst on cooldown\n- Whirlwind\n  - only on packs\n1. Heroic Strike over 50 rage\n\nSee [[loot]] for the rules."

local function guide(fields)
	local t = now()
	local r = { id = "G:" .. (t - 100), author = OFF, rev = 1, time = t, cls = "WARRIOR", spec = "FURY", ctx = "raid",
		title = "Fury in Molten Core", body = BODY, order = 10, created = t - 100 }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function check(rec, sender, dist)
	return select(2, S():Check("buildkit", rec, { sender = sender or "Officer", dist = dist or "GUILD" }))
end
local function accept(rec, sender) return S():Accept("buildkit", rec, { sender = sender or "Officer", dist = "GUILD" }) end
local function took(rec) return select(2, accept(rec)) end   -- the reason Store:Accept gives (transitions, expiry)

local function save(f, id, base)
	local fields = { cls = "WARRIOR", spec = "FURY", ctx = "raid", title = "Fury", body = BODY, order = 10 }
	for k, v in pairs(f or {}) do fields[k] = v end
	K():ResetRates()
	return K():SaveGuide(id, fields, base)
end

---------------------------------------------------------------------------------------------------------------------
describe("web addresses in a guide (SPEC-24 §10.1, SPEC-10 Q118)", function()
	before_boot(setup(3))

	it("finds ://, www., name.domain/… and the endings, and leaves ordinary text alone", function()
		for _, text in ipairs({ "see https://example.test/x", "ftp://a", "go to www.example", "WWW.Example",
			"wowhead.com", "at example.com, then", "Example.COM", "discord.gg/abc", "guide.io", "site.eu.",
			"example.test/path", "a forum.example.org page" }) do
			truthy(K().HasAddress(text), "an address: " .. text)
		end
		for _, text in ipairs({ "e.g. a tank", "3.5 seconds", "[[loot]]", "Mr. Smith", "and/or", "1.5/2 rage",
			"the .com era", "Ragnaros, then Majordomo.", "50% hit/crit", "" }) do
			falsy(K().HasAddress(text), "no address: " .. text)
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the shape of a guide (BKT-10, SPEC-24 §7.4)", function()
	before_boot(setup(3))

	it("accepts a well formed guide, every spec and content, a removal, and refuses every bad field", function()
		eq(check(guide()), nil)
		eq(check(guide({ spec = "ALL", ctx = "all" })), nil, "every spec, every content")
		eq(check(guide({ cls = "HUNTER", spec = "BEAST_MASTERY", ctx = "level", body = "" })), nil, "an empty text")
		eq(check({ id = "G:5", author = OFF, rev = 2, time = now(), del = true }), nil)
		local t = now()
		for _, bad in ipairs({
			{ id = "G:0" }, { id = "G:abc" }, { id = "G:" }, { id = "G:1234567890123" },
			{ cls = "MONK" }, { spec = "FROST" }, { spec = "all" }, { ctx = "dungeon" }, { ctx = "ALL" },
			{ title = "" }, { title = ("t"):rep(41) }, { title = "a\nb" }, { title = " Fury" }, { title = "a|cffb" },
			{ body = ("b"):rep(3001) }, { body = "a|Hitem:1|h[x]|h" }, { body = "a\tb" }, { body = "a\r\nb" },
			{ body = "read https://example.test" }, { body = "see wowhead.com" }, { title = "www.x" },
			{ order = 0 }, { order = 100 }, { order = 1.5 }, { order = "10" },
			{ created = t + 10 }, { created = "1" }, { x = 1 }, { del = true },
		}) do
			local k, v = next(bad)
			eq(check(guide(bad)), "owner", "refused: " .. tostring(k) .. " = " .. tostring(v))
		end
		eq(check(guide({ created = false })), "owner", "no creation")
		eq(check({ id = "G:5", author = OFF, rev = 2, time = now(), del = true, title = "x" }), "owner", "removed: no field")
	end)

	it("keeps the fullest guide under the set's 4096 bytes", function()
		local full = guide({ title = ("t"):rep(40), body = (("w"):rep(59) .. "\n"):rep(50) })
		eq(#full.body, 3000)
		local bytes = A().Config.EstimateSize(full)
		T.log(("buildkit: the fullest guide is %d B (limit %d)"):format(bytes, K().GUIDE_BYTES))
		truthy(bytes <= K().GUIDE_BYTES, "fullest " .. bytes)
		eq(check(full), nil)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who writes a guide (BKT-09)", function()
	before_boot(setup(3))

	it("takes an officer's, refuses a member's and a member's forgery, and gives a member no edit button", function()
		eq(check(guide()), nil)
		eq(check(guide({ author = BOB }), "Officer"), nil, "an officer relays any author")
		eq(check(guide({ author = BOB }), "Bob"), "authority")
		eq(check(guide(), "Bob"), "authority", "a forged officer's author")
		eq(select(2, save()), "authority", "a member cannot write one")
		truthy(accept(guide()))
		BS():SetAll("WARRIOR", "raid", "FURY")
		A().Shell:OpenView("guides")
		Mock.Advance(2)
		local f = A().Shell.views.guides.frame
		eq(V().rowsShown, 1)
		falsy(f.new:IsShown()); falsy(f.edit:IsShown()); falsy(f.remove:IsShown())
		isNil(E():Open())
		isNil(E():Open(guide().id))
		eq(select(2, V():Remove()), "authority")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an officer writes a guide (BKT-11, BKT-12, BKT-13)", function()
	before_boot(setup(1))

	it("saves cleaned, revises, keeps class and content, removes, and forgets it after 30 days", function()
		local rec = save({ title = "  Fury  ", body = "Get |cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r first.\r\n" })
		truthy(rec)
		truthy(rec.id:match("^G:%d+$"))
		eq(rec.title, "Fury")
		eq(rec.body, "Get [Thunderfury] first.\n", "an item link pasted becomes its name in brackets")
		eq(rec.created, math.floor(now()))
		local second = save({ title = "Arms", spec = "ARMS" })
		truthy(second.id ~= rec.id, "two in one second take the next number")
		local again = save({ title = "Fury, revised", spec = "ALL" }, rec.id, rec.rev)
		eq(again.rev, 2); eq(again.spec, "ALL"); eq(again.created, rec.created)
		eq(select(2, save({ ctx = "pvp" }, rec.id, again.rev)), "locked", "the content never changes")
		eq(select(2, save({ cls = "MAGE", spec = "FIRE" }, rec.id, again.rev)), "locked", "nor the class")
		-- a forged revision that moves it is refused by the receivers too
		eq(took(guide({ id = rec.id, rev = 9, time = now() + 1, created = rec.created, ctx = "pvp" })), "locked")
		eq(took(guide({ id = rec.id, rev = 9, time = now() + 1, created = rec.created + 1 })), "locked")
		local gone = K():RemoveGuide(rec.id, again.rev)
		eq(gone.del, true); isNil(gone.title); isNil(gone.body)
		isNil(K():Guide(rec.id))
		eq(select(2, K():RemoveGuide(rec.id)), "missing")
		eq(select(2, save({}, rec.id, gone.rev)), "missing")
		-- a removed guide does not open again, even from a later revision; an older one is merely older
		eq(took(guide({ id = rec.id, rev = 9, time = now() + 2, created = rec.created })), "locked")
		eq(took(guide({ id = rec.id, rev = 1, created = rec.created })), Mock.engine and "locked" or "older")   -- the engine has no order of numbers: the state says it
		-- 30 days later the removal is forgotten, and an old removal is not taken
		falsy(K().Expired(gone, now() + 29 * 86400))
		truthy(K().Expired(gone, now() + 30 * 86400))
		eq(took({ id = "G:7", author = OFF, rev = 2, time = now() - 31 * 86400, del = true }), "expired")
		falsy(K().Expired({ id = "S:WARRIOR:FURY:raid", del = true, time = 1 }, now()), "a removed set stays")
	end)

	it("refuses bad fields and a web address before they leave", function()
		eq(select(2, save({ title = "" })), "title_empty")
		eq(select(2, save({ title = ("t"):rep(41) })), "title")
		eq(select(2, save({ body = ("b"):rep(3001) })), "body")
		eq(select(2, save({ body = "Read the guide at https://example.test/fury" })), "address", "a link is refused")
		eq(select(2, save({ title = "From wowhead.com" })), "address")
		eq(select(2, save({ order = 0 })), "order")
		eq(select(2, save({ spec = "FIRE" })), "spec")
		eq(select(2, save({ ctx = "dungeon" })), "context")
		eq(select(2, save({ cls = "MONK" })), "class")
		truthy(save({ body = "Use [[loot]], e.g. at 3.5 seconds." }), "the handbook's link stays text")
	end)

	it("does not replace a revision that changed while editing, unless the officer saves over it", function()
		local rec = save()
		truthy(accept(guide({ id = rec.id, rev = rec.rev + 1, time = now() + 1, created = rec.created, title = "Theirs" })))
		local none, why, author = save({ title = "Mine" }, rec.id, rec.rev)
		isNil(none); eq(why, "changed"); eq(author, OFF)
		eq(save({ title = "Mine" }, rec.id, false).rev, rec.rev + 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the guild's limits of the guides (BKT-14, SPEC-24 §7.5)", function()
	before_boot(setup(1))

	it("refuses a ninth guide of a class, a 41st of the guild and 48 000 bytes of text", function()
		for i = 1, 8 do truthy(save({ title = "W" .. i }), "warrior " .. i) end
		eq(select(2, save({ title = "W9" })), "limit")
		local n = 8
		for _, cls in ipairs({ "MAGE", "PRIEST", "ROGUE", "HUNTER" }) do
			local spec = A().Specs.Of(cls)[1].spec
			for i = 1, 8 do
				n = n + 1
				truthy(save({ cls = cls, spec = spec, title = cls .. i, body = "" }), cls .. " " .. i)
			end
		end
		eq(n, 40)
		eq(select(2, save({ cls = "DRUID", spec = A().Specs.Of("DRUID")[1].spec, title = "41" })), "limit")
		eq(K():GuideCount(), 40)
	end)

	it("refuses the text that passes 48 000 bytes", function()
		local full = (("w"):rep(59) .. "\n"):rep(50)
		local classes = { "WARRIOR", "MAGE" }
		for i = 1, 16 do
			local cls = classes[(i - 1) % 2 + 1]
			truthy(save({ cls = cls, spec = A().Specs.Of(cls)[1].spec, title = "Full " .. i, body = full }), "full " .. i)
		end
		local check_ = K():CheckGuide(nil, { cls = "ROGUE", title = "One more", body = "x" })
		eq(check_.reason, "total"); eq(check_.total, 48001)
		eq(select(2, save({ cls = "ROGUE", spec = "COMBAT", title = "One more", body = "x" })), "total")
		truthy(save({ cls = "ROGUE", spec = "COMBAT", title = "No text", body = "" }), "a guide without text still fits")
	end)

	it("keeps the guides over the limits it receives, shows the first by order and tells the officers", function()
		local t = now()
		for i = 1, 9 do
			truthy(accept(guide({ id = "G:" .. (t - 1000 + i), created = t - 1000 + i, title = ("G%d"):format(i), order = i })))
		end
		eq(S().stats.rejected, 0)
		eq(K():GuideCount({ cls = "WARRIOR" }), 8)
		eq(K():GuidesOver(), 1)
		BS():SetAll("WARRIOR", "raid", "FURY")
		A().Shell:OpenView("guides")
		Mock.Advance(2)
		local f = A().Shell.views.guides.frame
		eq(V().rowsShown, 8)
		truthy(f.over:IsShown())
		eq(f.over:GetText(), W()["BK_GUIDE_OVER"]:format(1))
		eq(V().list[8].title, "G8", "the ninth by order is the one not shown")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Guides page (SPEC-24 §10.2)", function()
	before_boot(setup(1))

	local function open()
		truthy(A().Shell:OpenView("guides"))
		Mock.Advance(2)
		return A().Shell.views.guides.frame
	end

	it("lists the class's guides for the chips, with All specs, and reads one without links", function()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the specs are in the chips (#879)
		BS():SetAll("WARRIOR", "raid", "FURY")
		local f = open()
		truthy(f.empty:IsShown())
		eq(f.empty:GetText(), W()["BK_GUIDE_EMPTY"])
		truthy(f.new:IsShown(), "officers have New guide")
		local t = now()
		local function g(n, fields)
			fields.id, fields.created, fields.time = "G:" .. (t - 500 + n), t - 500 + n, t
			return guide(fields)
		end
		truthy(accept(g(1, { title = "Fury raid", order = 20 })))
		truthy(accept(g(2, { title = "Every spec, every content", spec = "ALL", ctx = "all", order = 5 })))
		truthy(accept(g(3, { title = "Arms raid", spec = "ARMS", order = 1 })))
		truthy(accept(g(4, { title = "Fury PvP", ctx = "pvp" })))
		truthy(accept(g(5, { title = "Mage", cls = "MAGE", spec = "FIRE" })))
		falsy(f.empty:IsShown())
		local titles = {}
		for _, rec in ipairs(V().list) do titles[#titles + 1] = rec.title end
		deepEq(titles, { "Every spec, every content", "Fury raid" }, "the spec and every spec, the content and every content, by order")
		eq(f.rows[1].sub:GetText(), W()["BK_ALL_SPECS"] .. " · " .. W()["BK_ALL_CONTENT"])
		-- the chip All specs: every guide of the class in the content
		local chips = {}
		for _, id in ipairs(f.chrome.menu.ids) do
			if id:find("^spec:") then chips[#chips + 1] = id:sub(6) end
		end
		eq(chips[1], "ALL", "All specs is the first spec of the class in the menu")
		truthy(BS():SetSpec("ALL"))
		titles = {}
		for _, rec in ipairs(V().list) do titles[#titles + 1] = rec.title end
		deepEq(titles, { "Arms raid", "Every spec, every content", "Fury raid" })
		eq(BS():Pick().spec, "FURY", "the other pages keep their spec")
		truthy(BS():SetSpec("FURY"))
		falsy(BS():Pick().all)
		-- the reader: the first guide, its blocks, no link
		eq(f.title:GetText(), "Every spec, every content")
		truthy(V():Choose(V().list[2].id))
		eq(f.title:GetText(), "Fury raid")
		eq(V().blocks, #A().HandbookText.Blocks(BODY))
		local last = A().HandbookText.Blocks(BODY)
		local html = V().BlockHTML(last[#last])
		contains(html, "[[loot]]")
		falsy(html:find("<a", 1, true), "nothing to click")
		eq(V().BlockHTML({ kind = "p", text = "<b>x</b> & y" }), "<html><body><p>&lt;b&gt;x&lt;/b&gt; &amp; y</p></body></html>")
		truthy(f.edit:IsShown()); truthy(f.remove:IsShown())
		-- Remove asks once
		eq(select(2, V():Remove()), "confirm")
		eq(f.remove:GetLabel(), W()["BUILDS_CONFIRM"])
		truthy(V():Remove())
		eq(#V().list, 1)
		eq(#Mock.errors, 0)
	end)

	it("puts the list over the reader in a narrow room", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		truthy(accept(guide()))
		local f = open()
		f:SetSize(500, 600)
		V():Refresh()
		truthy(V().stacked)
		f:SetSize(1000, 600)
		V():Refresh()
		falsy(V().stacked)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the officers' editor of a guide (SPEC-24 §10.2)", function()
	before_boot(setup(1))

	it("refuses a pasted address with Save off and the reason, previews, saves, edits and removes", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		A().Shell:OpenView("guides")
		Mock.Advance(2)
		local d = E():Open()
		truthy(d)
		falsy(d.remove:IsShown())
		eq(d.reason, "title_empty")
		falsy(d.ok:IsEnabled())
		E():SetTitle("Fury in Molten Core")
		E():SetBody("# Opening\nRead https://example.test/fury first.")
		eq(d.reason, "address")
		falsy(d.ok:IsEnabled(), "a link pasted in the text turns Save off")
		contains(d.status:GetText(), W()["BK_ERR_GUIDE_ADDRESS"])
		eq(select(2, E():Save()), "address")
		E():SetBody(BODY)
		isNil(d.reason)
		truthy(d.ok:IsEnabled())
		eq(d.count:GetText(), W()["BK_GUIDE_COUNT"]:format(tostring(#BODY), "3,000"))
		truthy(E():TogglePreview())
		falsy(d.field:IsShown()); truthy(d.reader.scroll:IsShown())
		eq(d.reader.shown, #A().HandbookText.Blocks(BODY))
		falsy(E():TogglePreview())
		truthy(E():SetSpec("ALL"))
		truthy(E():SetContext("all"))
		E():SetOrder(0)
		eq(d.reason, "order")
		E():SetOrder(7)
		local rec = E():Save()
		truthy(rec)
		eq(rec.spec, "ALL"); eq(rec.ctx, "all"); eq(rec.order, 7); eq(rec.body, BODY)
		falsy(d:IsShown())
		eq(V().current.id, rec.id, "the page shows the guide saved")
		-- Edit: the fields come back, the content is fixed; Cancel over a change asks once; Remove asks once
		d = E():Open(rec.id)
		eq(d.titleBox:GetText(), "Fury in Molten Core")
		eq(d.orderBox:GetText(), "7")
		truthy(d.remove:IsShown())
		falsy(E():SetContext("pvp"), "the content of a saved guide does not change")
		E():SetTitle("Fury, revised")
		falsy(E():Cancel())
		truthy(E():Cancel())
		E():Open(rec.id)
		eq(select(2, E():Remove()), "confirm")
		truthy(E():Remove())
		isNil(K():Guide(rec.id))
		eq(#Mock.errors, 0)
	end)

	it("asks to save over a revision another officer wrote meanwhile", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local rec = save()
		local d = E():Open(rec.id)
		E():SetTitle("Mine")
		truthy(accept(guide({ id = rec.id, rev = rec.rev + 1, time = now() + 1, created = rec.created, title = "Theirs" })))
		falsy(E():Save())
		eq(d.armed, "changed")
		eq(d.ok:GetLabel(), W()["BUILDS_SAVE_OVER"])
		eq(E():Save().rev, rec.rev + 2)
		eq(K():Guide(rec.id).title, "Mine")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Between clients: the criterion
local function kitOn(Mk) Mk.features = { community = true, buildkit = true } end
local function released(Mk) Mk.features = { community = true, buildkit = false } end   -- a v0.18 client: no kit

describe("a guide between clients", function()
	it("reaches a member and reads the same; a link is refused; a member cannot write one; a v0.18 client gets nothing", function()
		local function mixed(Mk, i) if i == 4 then released(Mk) else kitOn(Mk) end end
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 3 }, setup = mixed, latency = { 0.05, 0.3 }, seed = 73 }
		sim:advance(60)
		local off = sim:client(1):addon()
		local rec = off.BuildKit:SaveGuide(nil, { cls = "WARRIOR", spec = "FURY", ctx = "raid", title = "Fury in Molten Core",
			body = BODY, order = 10 })
		truthy(rec)
		eq(select(2, off.BuildKit:SaveGuide(nil, { cls = "WARRIOR", spec = "FURY", ctx = "raid", title = "Elsewhere",
			body = "All of it on www.example.test", order = 10 })), "address", "the officer's link is refused")
		truthy(sim:advanceUntil(function() return sim:client(2):addon().Store:Get("buildkit", rec.id) end, 60))
		-- the member who comes later: the guides are in no summary, so nothing of them comes with the first exchange
		sim:client(3):login()
		sim:advance(25 * 60)
		local member = sim:client(3):addon()
		if not Mock.engine then   -- the engine brings the whole shelf of the pages, the guides too; what is asked by hand: Tests/test_engine_instance.lua
		isNil(member.Store:Get("buildkit", rec.id), "not in the waves of the first exchange")
		-- it opens the Guides page: an officer online is asked by WHISPER and answers to it only
		local whispers, guildRecs = 0, 0
		local T_ = off.Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			if msg.t == "REC" and msg.s == "buildkit" then
				if dist == "WHISPER" then whispers = whispers + 1 else guildRecs = guildRecs + 1 end
			end
			return original(self, dist, msg, opts)
		end
		member.BuildsShell:SetAll("WARRIOR", "raid", "FURY")
		truthy(member.Shell:OpenView("guides"))
		eq(member.GuidesView.fetch, "asking")
		eq(member.Sync:RequestGuides("WARRIOR"), "recent", "asked once for the class")
		eq(member.Sync:RequestGuides("MONK"), "invalid")
		truthy(sim:advanceUntil(function() return member.Store:Get("buildkit", rec.id) end, 60), "asked for and answered")
		eq(whispers, 1); eq(guildRecs, 0)
		sim:advance(2)
		isNil(member.GuidesView.fetch, "the asking line goes when the answer comes")
		-- asked again, the officer sends nothing it already gave
		eq(member.Sync:RequestGuides("WARRIOR", true), "sent")
		sim:advance(30)
		eq(whispers, 1, "nothing new to send")
		T_.Send = original
		end
		local theirs = member.BuildKit:Guide(rec.id)
		eq(theirs.title, rec.title)
		eq(theirs.body, rec.body, "reads the same")
		deepEq(member.HandbookText.Blocks(theirs.body), off.HandbookText.Blocks(rec.body))
		member.BuildsShell:SetAll("WARRIOR", "raid", "FURY")
		eq(member.GuidesView.List()[1].id, rec.id)
		-- a member cannot write one, and a forged guide with a link from an officer's name is refused
		eq(select(2, member.BuildKit:SaveGuide(nil, { cls = "WARRIOR", spec = "FURY", ctx = "raid", title = "Mine",
			body = "", order = 1 })), "authority")
		local t = rec.time
		local forged = { id = "G:" .. (t + 5), author = sim:client(1):guid(), rev = 1, time = t, cls = "WARRIOR",
			spec = "FURY", ctx = "raid", title = "Link", body = "https://example.test", order = 1, created = t }
		eq(select(2, member.Store:Check("buildkit", forged, { sender = sim:client(1).name, dist = "GUILD" })), "owner")
		-- the v0.18 client: nothing of it, no refusal
		eq(sim:client(4):addon().Store:Count("buildkit"), 0)
		for i = 1, 4 do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i) end
	end)
end)
